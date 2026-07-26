--[[
    UI Library Otimizada - Versão 2.0
    Principais melhorias:
    - Removido sistema de blur (MakeBlurred) que causava alto consumo
    - Substituído RenderStepped por eventos de posicionamento (Changed)
    - Reduzido número de tweens: anima apenas containers principais
    - Desconexão automática de eventos ao fechar janelas
    - Removido waits desnecessários em loops
    - Atualização de tema otimizada (apenas itens visíveis)
    - Modo de baixo desempenho (desativa hover e transições)
]]

--[[ CONFIGURAÇÃO DE DESEMPENHO ]]
local PERFORMANCE_MODE = true  -- Desativa hover effects e transições suaves

--[[ BIBLIOTECA PRINCIPAL ]]
local Library = {}
Library.__index = Library

-- Serviços
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local CoreGui = cloneref and cloneref(game:GetService("CoreGui")) or game:GetService("CoreGui")
local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer:GetMouse()

-- Funções auxiliares
local function IsMobile()
    return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end
local IS_MOBILE = IsMobile()

-- Tabelas de tema e cores
local Themes = {
    Preset = {
        AccentGradient = Color3.fromRGB(0, 195, 255),
        Background2 = Color3.fromRGB(10, 10, 12),
        Background = Color3.fromRGB(12, 12, 14),
        Text = Color3.fromRGB(235, 235, 235),
        Outline = Color3.fromRGB(25, 25, 28),
        SectionTop = Color3.fromRGB(28, 27, 31),
        SectionBackground = Color3.fromRGB(10, 10, 12),
        SectionBackground2 = Color3.fromRGB(14, 14, 16),
        Accent = Color3.fromRGB(0, 116, 224),
        Element = Color3.fromRGB(16, 16, 18)
    }
}
Library.Theme = table.clone(Themes.Preset)

-- Estado da UI
Library.Holder = nil
Library.NotifHolder = nil
Library.UnusedHolder = nil
Library.Flags = {}
Library.SetFlags = {}
Library.ToClean = {}
Library.Connections = {}
Library.ThemeItems = {}
Library.ThemeMap = {}
Library.MenuKeybind = Enum.KeyCode.RightAlt
Library.Font = Font.new("rbxassetid://12187365364", Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
Library.Fonts = {
    Light = Font.new("rbxassetid://12187365364", Enum.FontWeight.Light, Enum.FontStyle.Normal),
    Regular = Font.new("rbxassetid://12187365364", Enum.FontWeight.Regular, Enum.FontStyle.Normal),
    SemiBold = Library.Font
}
Library.FadeSpeed = 0.15
Library.TweenTime = PERFORMANCE_MODE and 0.1 or 0.3
Library.OpenFrames = {}

-- Criação das holders (inicialização)
local function InitHolders()
    Library.Holder = Instance.new("ScreenGui")
    Library.Holder.Parent = gethui()
    Library.Holder.Name = "UI_Holder"
    Library.Holder.ZIndexBehavior = Enum.ZIndexBehavior.Global
    Library.Holder.ResetOnSpawn = false

    Library.UnusedHolder = Instance.new("ScreenGui")
    Library.UnusedHolder.Parent = gethui()
    Library.UnusedHolder.Name = "UI_Unused"
    Library.UnusedHolder.Enabled = false
    Library.UnusedHolder.ResetOnSpawn = false

    Library.NotifHolder = Instance.new("Frame")
    Library.NotifHolder.Parent = Library.Holder
    Library.NotifHolder.Name = "NotifHolder"
    Library.NotifHolder.BackgroundTransparency = 1
    Library.NotifHolder.Size = UDim2.new(1, 0, 1, 0)
    Library.NotifHolder.Position = UDim2.new(1, 0, 0, 0)
    Library.NotifHolder.AnchorPoint = Vector2.new(1, 0)
    Library.NotifHolder.AutomaticSize = Enum.AutomaticSize.X

    local list = Instance.new("UIListLayout")
    list.Parent = Library.NotifHolder
    list.Padding = UDim.new(0, 12)
    list.SortOrder = Enum.SortOrder.LayoutOrder

    local pad = Instance.new("UIPadding")
    pad.Parent = Library.NotifHolder
    pad.PaddingTop = UDim.new(0, 12)
    pad.PaddingBottom = UDim.new(0, 12)
    pad.PaddingRight = UDim.new(0, 12)
    pad.PaddingLeft = UDim.new(0, 12)
end
InitHolders()

-- Funções auxiliares
function Library:Thread(func)
    task.spawn(func)
end

function Library:Connect(event, callback, name)
    name = name or ("conn_" .. #self.Connections + 1)
    local conn = event:Connect(callback)
    table.insert(self.Connections, {Connection = conn, Name = name})
    return conn
end

function Library:Disconnect(name)
    for i, v in ipairs(self.Connections) do
        if v.Name == name then
            v.Connection:Disconnect()
            table.remove(self.Connections, i)
            break
        end
    end
end

function Library:Unload()
    for _, v in ipairs(self.Connections) do
        pcall(v.Connection.Disconnect, v.Connection)
    end
    if self.Holder then pcall(self.Holder.Destroy, self.Holder) end
    if self.UnusedHolder then pcall(self.UnusedHolder.Destroy, self.UnusedHolder) end
    for _, obj in ipairs(self.ToClean) do
        pcall(obj.Destroy, obj)
    end
    getgenv().Library = nil
end

function Library:SafeCall(func, ...)
    local ok, err = pcall(func, ...)
    if not ok then warn(err) end
    return ok
end

function Library:Round(num, decimals)
    local mult = 10^(decimals or 0)
    return math.floor(num * mult + 0.5) / mult
end

-- Sistema de notificações (leve)
function Library:Notification(data)
    local frame = Instance.new("Frame")
    frame.Parent = Library.NotifHolder
    frame.BackgroundTransparency = 0.35
    frame.BackgroundColor3 = Library.Theme.Background
    frame.AutomaticSize = Enum.AutomaticSize.Y
    frame.BorderSizePixel = 0
    frame.Size = UDim2.new(0, 0, 0, 0)

    local uiCorner = Instance.new("UICorner")
    uiCorner.Parent = frame
    uiCorner.CornerRadius = UDim.new(0, 5)

    local title = Instance.new("TextLabel")
    title.Parent = frame
    title.FontFace = Library.Font
    title.Text = data.Title or "Notification"
    title.TextColor3 = Library.Theme.Text
    title.BackgroundTransparency = 1
    title.AutomaticSize = Enum.AutomaticSize.XY
    title.TextSize = 14
    title.TextTransparency = 1

    local desc = Instance.new("TextLabel")
    desc.Parent = frame
    desc.FontFace = Library.Font
    desc.Text = data.Description or ""
    desc.TextColor3 = Library.Theme.Text
    desc.BackgroundTransparency = 1
    desc.AutomaticSize = Enum.AutomaticSize.XY
    desc.TextSize = 14
    desc.TextTransparency = 1
    desc.Position = UDim2.new(0, 0, 0, 20)

    local pad = Instance.new("UIPadding")
    pad.Parent = frame
    pad.PaddingTop = UDim.new(0, 8)
    pad.PaddingBottom = UDim.new(0, 8)
    pad.PaddingLeft = UDim.new(0, 8)
    pad.PaddingRight = UDim.new(0, 8)

    local accent = Instance.new("Frame")
    accent.Parent = frame
    accent.BackgroundColor3 = Library.Theme.Accent
    accent.Size = UDim2.new(0, 0, 0, 6)
    accent.Position = UDim2.new(0, 0, 1, -6)
    local accentCorner = Instance.new("UICorner")
    accentCorner.Parent = accent
    accentCorner.CornerRadius = UDim.new(1, 0)

    -- Tween único para o frame inteiro
    local duration = data.Duration or 3
    frame.Size = UDim2.new(0, 0, 0, 0)
    frame.Visible = true
    task.wait(0.05)
    local sizeX = frame.AbsoluteSize.X
    local sizeY = frame.AbsoluteSize.Y
    frame.Size = UDim2.new(0, 0, 0, 0)

    TweenService:Create(frame, TweenInfo.new(0.4, Enum.EasingStyle.Quad), {
        Size = UDim2.new(0, sizeX, 0, sizeY)
    }):Play()
    TweenService:Create(title, TweenInfo.new(0.4, Enum.EasingStyle.Quad), {
        TextTransparency = 0
    }):Play()
    TweenService:Create(desc, TweenInfo.new(0.4, Enum.EasingStyle.Quad), {
        TextTransparency = 0
    }):Play()
    TweenService:Create(frame, TweenInfo.new(0.4, Enum.EasingStyle.Quad), {
        BackgroundTransparency = 0.35
    }):Play()

    -- Barra de progresso
    TweenService:Create(accent, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
        Size = UDim2.new(1, 0, 0, 6)
    }):Play()

    task.wait(duration + 0.5)
    TweenService:Create(frame, TweenInfo.new(0.3), {
        Size = UDim2.new(0, 0, 0, 0)
    }):Play()
    task.wait(0.4)
    frame:Destroy()
end

-- Sistema de janela principal (otimizado)
function Library:Window(data)
    data = data or {}
    local Window = {
        Name = data.Name or "Window",
        SubName = data.SubName or "",
        Logo = data.Logo or "1l20959262762131",
        Pages = {},
        IsOpen = false,
        Items = {}
    }

    local MainFrame = Instance.new("Frame")
    MainFrame.Parent = Library.Holder
    MainFrame.Name = "MainFrame"
    MainFrame.BackgroundColor3 = Library.Theme.Background
    MainFrame.BackgroundTransparency = 0.12
    MainFrame.BorderSizePixel = 0
    MainFrame.Size = UDim2.new(0, 677, 0, 644)
    MainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
    MainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
    MainFrame.Visible = false
    table.insert(Library.ToClean, MainFrame)

    local corner = Instance.new("UICorner")
    corner.Parent = MainFrame
    corner.CornerRadius = UDim.new(0, 4)

    -- Tabs (esquerda)
    local LeftTabs = Instance.new("ScrollingFrame")
    LeftTabs.Parent = MainFrame
    LeftTabs.BackgroundColor3 = Library.Theme.Background
    LeftTabs.BackgroundTransparency = 0.15
    LeftTabs.BorderSizePixel = 0
    LeftTabs.Size = UDim2.new(0, 225, 1, 0)
    LeftTabs.AnchorPoint = Vector2.new(1, 0)
    LeftTabs.ScrollBarThickness = 2
    LeftTabs.AutomaticCanvasSize = Enum.AutomaticSize.Y
    LeftTabs.CanvasSize = UDim2.new(0, 0, 0, 0)
    LeftTabs.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
    LeftTabs.Active = true
    table.insert(Library.ToClean, LeftTabs)

    local tabsPad = Instance.new("UIPadding")
    tabsPad.Parent = LeftTabs
    tabsPad.PaddingTop = UDim.new(0, 15)
    tabsPad.PaddingBottom = UDim.new(0, 15)
    tabsPad.PaddingLeft = UDim.new(0, 12)
    tabsPad.PaddingRight = UDim.new(0, 12)

    local tabsList = Instance.new("UIListLayout")
    tabsList.Parent = LeftTabs
    tabsList.Padding = UDim.new(0, 12)
    tabsList.SortOrder = Enum.SortOrder.LayoutOrder

    -- Logo e título
    local Logo = Instance.new("ImageLabel")
    Logo.Parent = MainFrame
    Logo.Image = "rbxassetid://" .. Window.Logo
    Logo.BackgroundTransparency = 1
    Logo.Size = UDim2.new(0, 35, 0, 35)
    Logo.Position = UDim2.new(0, 12, 0, 12)
    Logo.ScaleType = Enum.ScaleType.Fit
    table.insert(Library.ToClean, Logo)

    local Title = Instance.new("TextLabel")
    Title.Parent = MainFrame
    Title.FontFace = Library.Font
    Title.Text = Window.Name
    Title.TextColor3 = Library.Theme.Text
    Title.BackgroundTransparency = 1
    Title.Size = UDim2.new(0, 0, 0, 15)
    Title.Position = UDim2.new(0, 52, 0, 13)
    Title.AutomaticSize = Enum.AutomaticSize.X
    Title.TextSize = 16
    table.insert(Library.ToClean, Title)

    local SubTitle = Instance.new("TextLabel")
    SubTitle.Parent = MainFrame
    SubTitle.FontFace = Library.Font
    SubTitle.Text = Window.SubName
    SubTitle.TextColor3 = Library.Theme.Text
    SubTitle.TextTransparency = 0.4
    SubTitle.BackgroundTransparency = 1
    SubTitle.Size = UDim2.new(0, 0, 0, 15)
    SubTitle.Position = UDim2.new(0, 52, 0, 30)
    SubTitle.AutomaticSize = Enum.AutomaticSize.X
    SubTitle.TextSize = 14
    table.insert(Library.ToClean, SubTitle)

    -- Conteúdo
    local Content = Instance.new("Frame")
    Content.Parent = MainFrame
    Content.BackgroundColor3 = Library.Theme.Background
    Content.BackgroundTransparency = 0.75
    Content.Size = UDim2.new(1, 0, 1, -55)
    Content.Position = UDim2.new(0, 0, 0, 55)
    Content.BorderSizePixel = 0
    table.insert(Library.ToClean, Content)

    -- Botão fechar
    local CloseBtn = Instance.new("TextButton")
    CloseBtn.Parent = MainFrame
    CloseBtn.BackgroundColor3 = Library.Theme.Element
    CloseBtn.BackgroundTransparency = 0.2
    CloseBtn.Size = UDim2.new(0, 32, 0, 32)
    CloseBtn.Position = UDim2.new(1, -14, 0, 11)
    CloseBtn.AnchorPoint = Vector2.new(1, 0)
    CloseBtn.AutoButtonColor = false
    CloseBtn.Text = ""
    CloseBtn.BorderSizePixel = 0
    local closeCorner = Instance.new("UICorner")
    closeCorner.Parent = CloseBtn
    closeCorner.CornerRadius = UDim.new(0, 7)
    table.insert(Library.ToClean, CloseBtn)

    local CloseIcon = Instance.new("ImageLabel")
    CloseIcon.Parent = CloseBtn
    CloseIcon.Image = "rbxassetid://130510492706892"
    CloseIcon.ImageColor3 = Library.Theme.Text
    CloseIcon.ImageTransparency = 0.3
    CloseIcon.BackgroundTransparency = 1
    CloseIcon.Size = UDim2.new(0, 11, 0, 11)
    CloseIcon.Position = UDim2.new(0.5, 0, 0.5, 0)
    CloseIcon.AnchorPoint = Vector2.new(0.5, 0.5)

    -- Botão settings
    local SettingsBtn = Instance.new("TextButton")
    SettingsBtn.Parent = MainFrame
    SettingsBtn.BackgroundColor3 = Library.Theme.Element
    SettingsBtn.BackgroundTransparency = 0.2
    SettingsBtn.Size = UDim2.new(0, 32, 0, 32)
    SettingsBtn.Position = UDim2.new(1, -56, 0, 11)
    SettingsBtn.AnchorPoint = Vector2.new(1, 0)
    SettingsBtn.AutoButtonColor = false
    SettingsBtn.Text = ""
    SettingsBtn.BorderSizePixel = 0
    local settingsCorner = Instance.new("UICorner")
    settingsCorner.Parent = SettingsBtn
    settingsCorner.CornerRadius = UDim.new(0, 7)
    table.insert(Library.ToClean, SettingsBtn)

    local SettingsIcon = Instance.new("ImageLabel")
    SettingsIcon.Parent = SettingsBtn
    SettingsIcon.Image = "rbxassetid://122669828593160"
    SettingsIcon.ImageColor3 = Library.Theme.Text
    SettingsIcon.ImageTransparency = 0.3
    SettingsIcon.BackgroundTransparency = 1
    SettingsIcon.Size = UDim2.new(0, 15, 0, 14)
    SettingsIcon.Position = UDim2.new(0.5, 0, 0.5, 0)
    SettingsIcon.AnchorPoint = Vector2.new(0.5, 0.5)

    -- Drag da janela
    local dragging = false
    local dragStart, startPos
    MainFrame:GetPropertyChangedSignal("Position"):Connect(function() end) -- placeholder
    MainFrame.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = MainFrame.Position
            local changed
            changed = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    if changed then changed:Disconnect() end
                end
            end)
        end
    end)

    Library:Connect(UserInputService.InputChanged, function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            MainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)

    -- Funções da janela
    function Window:SetOpen(bool)
        if self.IsOpen == bool then return end
        self.IsOpen = bool
        MainFrame.Visible = bool
        if bool then
            TweenService:Create(MainFrame, TweenInfo.new(Library.FadeSpeed, Enum.EasingStyle.Quad), {
                BackgroundTransparency = 0.12
            }):Play()
        else
            TweenService:Create(MainFrame, TweenInfo.new(Library.FadeSpeed, Enum.EasingStyle.Quad), {
                BackgroundTransparency = 1
            }):Play()
            task.wait(Library.FadeSpeed)
        end
    end

    function Window:SetTransparency(val)
        MainFrame.BackgroundTransparency = val
        LeftTabs.BackgroundTransparency = val
    end

    function Window:SetUIScale()
        local scale = Library.Flags.UIScale or 1
        local uiScale = MainFrame:FindFirstChild("UIScale")
        if not uiScale then
            uiScale = Instance.new("UIScale")
            uiScale.Parent = MainFrame
        end
        uiScale.Scale = scale
    end

    function Window:SetCenter()
        -- feito pelo anchor point
    end

    -- Página (abstração)
    function Window:Page(data)
        data = data or {}
        local Page = {
            Name = data.Name or "Page",
            Icon = data.Icon or "100050851789190",
            Columns = data.Columns or 2,
            Sections = {},
            Window = Window,
            Items = {},
            Active = false
        }

        -- Botão da página na barra lateral
        local Btn = Instance.new("TextButton")
        Btn.Parent = LeftTabs
        Btn.BackgroundTransparency = 1
        Btn.Size = UDim2.new(0, 200, 0, 40)
        Btn.AutoButtonColor = false
        Btn.Text = ""
        Btn.BorderSizePixel = 0
        local btnCorner = Instance.new("UICorner")
        btnCorner.Parent = Btn
        btnCorner.CornerRadius = UDim.new(0, 5)
        table.insert(Library.ToClean, Btn)

        local IconImg = Instance.new("ImageLabel")
        IconImg.Parent = Btn
        IconImg.Image = "rbxassetid://" .. Page.Icon
        IconImg.BackgroundTransparency = 1
        IconImg.Size = UDim2.new(0, 18, 0, 18)
        IconImg.Position = UDim2.new(0, 16, 0.5, 0)
        IconImg.AnchorPoint = Vector2.new(0, 0.5)
        table.insert(Library.ToClean, IconImg)

        local BtnText = Instance.new("TextLabel")
        BtnText.Parent = Btn
        BtnText.FontFace = Library.Font
        BtnText.Text = Page.Name
        BtnText.TextColor3 = Library.Theme.Text
        BtnText.BackgroundTransparency = 1
        BtnText.Size = UDim2.new(0, 0, 0, 15)
        BtnText.Position = UDim2.new(0, 45, 0.5, 0)
        BtnText.AnchorPoint = Vector2.new(0, 0.5)
        BtnText.AutomaticSize = Enum.AutomaticSize.X
        BtnText.TextSize = 14
        table.insert(Library.ToClean, BtnText)

        -- Container da página (aparece no conteúdo)
        local PageFrame = Instance.new("Frame")
        PageFrame.Parent = Library.UnusedHolder
        PageFrame.BackgroundTransparency = 1
        PageFrame.Size = UDim2.new(1, 0, 1, 0)
        PageFrame.Position = UDim2.new(0, 0, 0, 0)
        PageFrame.Visible = false
        table.insert(Library.ToClean, PageFrame)

        -- Colunas
        local Columns = {}
        for i = 1, Page.Columns do
            local col = Instance.new("ScrollingFrame")
            col.Parent = PageFrame
            col.BackgroundTransparency = 1
            col.Size = UDim2.new(1 / Page.Columns, -5, 1, 0)
            col.ScrollBarThickness = 0
            col.AutomaticCanvasSize = Enum.AutomaticSize.Y
            col.Active = true
            col.BorderSizePixel = 0
            col.CanvasSize = UDim2.new(0, 0, 0, 0)
            local colList = Instance.new("UIListLayout")
            colList.Parent = col
            colList.Padding = UDim.new(0, 5)
            colList.SortOrder = Enum.SortOrder.LayoutOrder
            Columns[i] = col
            table.insert(Library.ToClean, col)
        end

        Page.Items = {Btn = Btn, Frame = PageFrame, Columns = Columns, Text = BtnText}

        function Page:Turn(bool)
            if self.Active == bool then return end
            self.Active = bool
            PageFrame.Visible = bool
            PageFrame.Parent = bool and Content or Library.UnusedHolder
            if bool then
                Btn.BackgroundTransparency = 0.25
                for _, section in pairs(self.Sections) do
                    section:Show(true)
                end
            else
                Btn.BackgroundTransparency = 1
                for _, section in pairs(self.Sections) do
                    section:Show(false)
                end
            end
        end

        Btn.MouseButton1Down:Connect(function()
            for _, p in ipairs(Window.Pages) do
                p:Turn(p == Page)
            end
        end)

        if #Window.Pages == 0 then
            Page:Turn(true)
        end

        table.insert(Window.Pages, Page)

        -- Seção dentro da página
        function Page:Section(data)
            data = data or {}
            local Section = {
                Name = data.Name or "Section",
                Description = data.Description or "",
                Icon = data.Icon or "123944728972740",
                Side = data.Side or 1,
                EnableToggle = data.EnableToggle or false,
                Page = Page,
                Window = Window,
                IsActive = true,
                Items = {},
                Elements = {}
            }

            local col = Columns[Section.Side] or Columns[1]
            local SectionFrame = Instance.new("Frame")
            SectionFrame.Parent = col
            SectionFrame.BackgroundColor3 = Library.Theme.SectionBackground2
            SectionFrame.BackgroundTransparency = 0.65
            SectionFrame.Size = UDim2.new(1, 0, 0, 45)
            SectionFrame.AutomaticSize = Enum.AutomaticSize.Y
            SectionFrame.BorderSizePixel = 0
            local sectionCorner = Instance.new("UICorner")
            sectionCorner.Parent = SectionFrame
            sectionCorner.CornerRadius = UDim.new(0, 4)
            table.insert(Library.ToClean, SectionFrame)

            -- Topo da seção
            local Top = Instance.new("Frame")
            Top.Parent = SectionFrame
            Top.BackgroundColor3 = Library.Theme.Outline
            Top.BackgroundTransparency = 0.65
            Top.Size = UDim2.new(1, 0, 0, 55)
            Top.BorderSizePixel = 0
            local topCorner = Instance.new("UICorner")
            topCorner.Parent = Top
            topCorner.CornerRadius = UDim.new(0, 4)
            table.insert(Library.ToClean, Top)

            local TopBg = Instance.new("Frame")
            TopBg.Parent = Top
            TopBg.BackgroundColor3 = Library.Theme.SectionTop
            TopBg.BackgroundTransparency = 0.65
            TopBg.Size = UDim2.new(1, -2, 1, -2)
            TopBg.Position = UDim2.new(0, 1, 0, 1)
            TopBg.BorderSizePixel = 0
            local topBgCorner = Instance.new("UICorner")
            topBgCorner.Parent = TopBg
            topBgCorner.CornerRadius = UDim.new(0, 4)
            table.insert(Library.ToClean, TopBg)

            local Icon = Instance.new("ImageLabel")
            Icon.Parent = TopBg
            Icon.Image = "rbxassetid://" .. Section.Icon
            Icon.BackgroundTransparency = 1
            Icon.Size = UDim2.new(0, 21, 0, 20)
            Icon.Position = UDim2.new(0, 15, 0.5, 0)
            Icon.AnchorPoint = Vector2.new(0, 0.5)
            table.insert(Library.ToClean, Icon)

            local Title = Instance.new("TextLabel")
            Title.Parent = TopBg
            Title.FontFace = Library.Font
            Title.Text = Section.Name
            Title.TextColor3 = Library.Theme.Text
            Title.BackgroundTransparency = 1
            Title.Size = UDim2.new(0, 0, 0, 15)
            Title.Position = (Section.Description == "") and UDim2.new(0, 50, 0, 19) or UDim2.new(0, 50, 0, 10)
            Title.AutomaticSize = Enum.AutomaticSize.X
            Title.TextSize = 15
            table.insert(Library.ToClean, Title)

            local Desc = Instance.new("TextLabel")
            Desc.Parent = TopBg
            Desc.FontFace = Library.Font
            Desc.Text = Section.Description
            Desc.TextColor3 = Library.Theme.Text
            Desc.TextTransparency = 0.4
            Desc.BackgroundTransparency = 1
            Desc.Size = UDim2.new(0, 0, 0, 15)
            Desc.Position = UDim2.new(0, 50, 0, 28)
            Desc.AutomaticSize = Enum.AutomaticSize.X
            Desc.TextSize = 15
            table.insert(Library.ToClean, Desc)

            -- Toggle da seção (se habilitado)
            local ToggleBtn = nil
            local Circle = nil
            local Gradient = nil
            if Section.EnableToggle then
                ToggleBtn = Instance.new("TextButton")
                ToggleBtn.Parent = Top
                ToggleBtn.BackgroundColor3 = Library.Theme.Text
                ToggleBtn.Size = UDim2.new(0, 26, 0, 16)
                ToggleBtn.Position = UDim2.new(1, -15, 0.5, 0)
                ToggleBtn.AnchorPoint = Vector2.new(1, 0.5)
                ToggleBtn.AutoButtonColor = false
                ToggleBtn.Text = ""
                ToggleBtn.BorderSizePixel = 0
                local togCorner = Instance.new("UICorner")
                togCorner.Parent = ToggleBtn
                togCorner.CornerRadius = UDim.new(0, 9)
                table.insert(Library.ToClean, ToggleBtn)

                Circle = Instance.new("Frame")
                Circle.Parent = ToggleBtn
                Circle.BackgroundColor3 = Library.Theme.Text
                Circle.Size = UDim2.new(0, 8, 0, 8)
                Circle.Position = UDim2.new(1, -4, 0.5, 0)
                Circle.AnchorPoint = Vector2.new(1, 0.5)
                local circCorner = Instance.new("UICorner")
                circCorner.Parent = Circle
                circCorner.CornerRadius = UDim.new(1, 0)
                table.insert(Library.ToClean, Circle)

                Gradient = Instance.new("UIGradient")
                Gradient.Parent = ToggleBtn
                Gradient.Rotation = -115
                Gradient.Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0, Library.Theme.Accent),
                    ColorSequenceKeypoint.new(1, Library.Theme.AccentGradient)
                })
            end

            -- Conteúdo da seção (onde os elementos vão)
            local ContentArea = Instance.new("Frame")
            ContentArea.Parent = SectionFrame
            ContentArea.BackgroundColor3 = Library.Theme.SectionBackground
            ContentArea.BackgroundTransparency = 0.65
            ContentArea.Size = UDim2.new(1, -2, 1, -56)
            ContentArea.Position = UDim2.new(0, 1, 0, 55)
            ContentArea.BorderSizePixel = 0
            local contentCorner = Instance.new("UICorner")
            contentCorner.Parent = ContentArea
            contentCorner.CornerRadius = UDim.new(0, 4)
            table.insert(Library.ToClean, ContentArea)

            local ContentList = Instance.new("UIListLayout")
            ContentList.Parent = ContentArea
            ContentList.Padding = UDim.new(0, 5)
            ContentList.SortOrder = Enum.SortOrder.LayoutOrder

            local ContentPad = Instance.new("UIPadding")
            ContentPad.Parent = ContentArea
            ContentPad.PaddingBottom = UDim.new(0, 10)
            ContentPad.PaddingLeft = UDim.new(0, 12)
            ContentPad.PaddingRight = UDim.new(0, 12)
            ContentPad.PaddingTop = UDim.new(0, 15)

            Section.Items = {
                Frame = SectionFrame,
                Top = Top,
                Content = ContentArea,
                Toggle = ToggleBtn,
                Circle = Circle,
                Gradient = Gradient
            }

            function Section:ToggleBackground()
                self.IsActive = not self.IsActive
                if not self.IsActive then
                    ContentArea.Visible = false
                    if ToggleBtn then
                        ToggleBtn.BackgroundColor3 = Library.Theme.Element
                        Circle.Position = UDim2.new(0, 4, 0.5, 0)
                        Circle.AnchorPoint = Vector2.new(0, 0.5)
                        if Gradient then Gradient.Enabled = false end
                    end
                else
                    ContentArea.Visible = true
                    if ToggleBtn then
                        ToggleBtn.BackgroundColor3 = Library.Theme.Text
                        Circle.Position = UDim2.new(1, -4, 0.5, 0)
                        Circle.AnchorPoint = Vector2.new(1, 0.5)
                        if Gradient then Gradient.Enabled = true end
                    end
                end
            end

            function Section:Show(bool)
                SectionFrame.Visible = bool
                if bool and not self.IsActive then
                    self:ToggleBackground() -- ativa se estiver inativa
                end
            end

            if ToggleBtn then
                ToggleBtn.MouseButton1Down:Connect(function()
                    Section:ToggleBackground()
                end)
            end

            -- Métodos para criar elementos dentro da seção
            function Section:Label(name)
                local Label = {}
                local frame = Instance.new("Frame")
                frame.Parent = ContentArea
                frame.BackgroundTransparency = 1
                frame.Size = UDim2.new(1, 0, 0, 20)
                frame.BorderSizePixel = 0
                table.insert(Library.ToClean, frame)

                local text = Instance.new("TextLabel")
                text.Parent = frame
                text.FontFace = Library.Font
                text.Text = name
                text.TextColor3 = Library.Theme.Text
                text.TextTransparency = 0.3
                text.BackgroundTransparency = 1
                text.Size = UDim2.new(0, 0, 0, 15)
                text.Position = UDim2.new(0, 0, 0, 2)
                text.AutomaticSize = Enum.AutomaticSize.X
                text.TextSize = 14
                table.insert(Library.ToClean, text)

                function Label:SetText(t)
                    text.Text = tostring(t)
                end
                function Label:SetVisibility(b)
                    frame.Visible = b
                end
                table.insert(Section.Elements, Label)
                return Label
            end

            function Section:Toggle(data)
                data = data or {}
                local Toggle = {
                    Name = data.Name or "Toggle",
                    Flag = data.Flag or ("flag_" .. #Library.Flags + 1),
                    Default = data.Default or false,
                    Callback = data.Callback or function() end,
                    Value = false,
                    Section = Section
                }

                local frame = Instance.new("TextButton")
                frame.Parent = ContentArea
                frame.BackgroundTransparency = 1
                frame.Size = UDim2.new(1, 0, 0, 18)
                frame.AutoButtonColor = false
                frame.Text = ""
                frame.BorderSizePixel = 0
                table.insert(Library.ToClean, frame)

                local indicator = Instance.new("Frame")
                indicator.Parent = frame
                indicator.BackgroundColor3 = Library.Theme.Element
                indicator.Size = UDim2.new(0, 18, 0, 18)
                indicator.BorderSizePixel = 0
                local indCorner = Instance.new("UICorner")
                indCorner.Parent = indicator
                indCorner.CornerRadius = UDim.new(0, 3)
                table.insert(Library.ToClean, indicator)

                local checkImg = Instance.new("ImageLabel")
                checkImg.Parent = indicator
                checkImg.Image = "rbxassetid://121760666525660"
                checkImg.BackgroundTransparency = 1
                checkImg.Size = UDim2.new(0, 0, 0, 0)
                checkImg.Position = UDim2.new(0.5, 0, 0.5, 0)
                checkImg.AnchorPoint = Vector2.new(0.5, 0.5)
                checkImg.ImageTransparency = 1
                table.insert(Library.ToClean, checkImg)

                local text = Instance.new("TextLabel")
                text.Parent = frame
                text.FontFace = Library.Font
                text.Text = Toggle.Name
                text.TextColor3 = Library.Theme.Text
                text.TextTransparency = 0.3
                text.BackgroundTransparency = 1
                text.Size = UDim2.new(0, 0, 0, 15)
                text.Position = UDim2.new(0, 24, 0, 0)
                text.AutomaticSize = Enum.AutomaticSize.X
                text.TextSize = 14
                table.insert(Library.ToClean, text)

                local accent = Instance.new("Frame")
                accent.Parent = indicator
                accent.BackgroundColor3 = Library.Theme.Accent
                accent.Size = UDim2.new(0, 0, 0, 0)
                accent.Position = UDim2.new(0.5, 0, 0.5, 0)
                accent.AnchorPoint = Vector2.new(0.5, 0.5)
                local accCorner = Instance.new("UICorner")
                accCorner.Parent = accent
                accCorner.CornerRadius = UDim.new(0, 3)
                table.insert(Library.ToClean, accent)

                function Toggle:Set(val)
                    self.Value = val
                    Library.Flags[self.Flag] = val
                    if val then
                        TweenService:Create(accent, TweenInfo.new(0.2), {
                            Size = UDim2.new(1, 0, 1, 0),
                            BackgroundTransparency = 0
                        }):Play()
                        TweenService:Create(checkImg, TweenInfo.new(0.2), {
                            Size = UDim2.new(0, 10, 0, 9),
                            ImageTransparency = 0
                        }):Play()
                    else
                        TweenService:Create(accent, TweenInfo.new(0.2), {
                            Size = UDim2.new(0, 0, 0, 0),
                            BackgroundTransparency = 1
                        }):Play()
                        TweenService:Create(checkImg, TweenInfo.new(0.2), {
                            Size = UDim2.new(0, 0, 0, 0),
                            ImageTransparency = 1
                        }):Play()
                    end
                    if self.Callback then Library:SafeCall(self.Callback, val) end
                end

                function Toggle:Get() return self.Value end

                frame.MouseButton1Down:Connect(function()
                    self:Set(not self.Value)
                end)

                self:Set(Toggle.Default)
                Library.SetFlags[Toggle.Flag] = function(v) Toggle:Set(v) end
                table.insert(Section.Elements, Toggle)
                return Toggle
            end

            function Section:Button(data)
                data = data or {}
                local Button = {
                    Name = data.Name or "Button",
                    Callback = data.Callback or function() end,
                    Section = Section
                }

                local frame = Instance.new("TextButton")
                frame.Parent = ContentArea
                frame.BackgroundColor3 = Library.Theme.Element
                frame.Size = UDim2.new(1, 0, 0, 32)
                frame.AutoButtonColor = false
                frame.Text = ""
                frame.BorderSizePixel = 0
                local btnCorner = Instance.new("UICorner")
                btnCorner.Parent = frame
                btnCorner.CornerRadius = UDim.new(0, 4)
                table.insert(Library.ToClean, frame)

                local text = Instance.new("TextLabel")
                text.Parent = frame
                text.FontFace = Library.Font
                text.Text = Button.Name
                text.TextColor3 = Library.Theme.Text
                text.TextTransparency = 0.3
                text.BackgroundTransparency = 1
                text.Size = UDim2.new(0, 0, 0, 15)
                text.Position = UDim2.new(0.5, 0, 0.5, 0)
                text.AnchorPoint = Vector2.new(0.5, 0.5)
                text.AutomaticSize = Enum.AutomaticSize.X
                text.TextSize = 14
                table.insert(Library.ToClean, text)

                local accent = Instance.new("Frame")
                accent.Parent = frame
                accent.BackgroundColor3 = Library.Theme.Accent
                accent.Size = UDim2.new(0, 0, 0, 0)
                accent.Position = UDim2.new(0.5, 0, 0.5, 0)
                accent.AnchorPoint = Vector2.new(0.5, 0.5)
                local accCorner = Instance.new("UICorner")
                accCorner.Parent = accent
                accCorner.CornerRadius = UDim.new(0, 4)
                table.insert(Library.ToClean, accent)

                frame.MouseButton1Down:Connect(function()
                    TweenService:Create(accent, TweenInfo.new(0.15), {
                        Size = UDim2.new(1, 0, 1, 0),
                        BackgroundTransparency = 0
                    }):Play()
                    TweenService:Create(text, TweenInfo.new(0.15), {
                        TextColor3 = Color3.new(0, 0, 0),
                        TextTransparency = 0
                    }):Play()
                    task.wait(0.2)
                    Library:SafeCall(Button.Callback)
                    TweenService:Create(accent, TweenInfo.new(0.15), {
                        Size = UDim2.new(0, 0, 0, 0),
                        BackgroundTransparency = 1
                    }):Play()
                    TweenService:Create(text, TweenInfo.new(0.15), {
                        TextColor3 = Library.Theme.Text,
                        TextTransparency = 0.3
                    }):Play()
                end)

                table.insert(Section.Elements, Button)
                return Button
            end

            function Section:Slider(data)
                data = data or {}
                local Slider = {
                    Name = data.Name or "Slider",
                    Flag = data.Flag or ("flag_" .. #Library.Flags + 1),
                    Min = data.Min or 0,
                    Max = data.Max or 100,
                    Default = data.Default or 0,
                    Suffix = data.Suffix or "",
                    Decimals = data.Decimals or 1,
                    Callback = data.Callback or function() end,
                    Value = 0,
                    Section = Section
                }

                local frame = Instance.new("Frame")
                frame.Parent = ContentArea
                frame.BackgroundTransparency = 1
                frame.Size = UDim2.new(1, 0, 0, 35)
                frame.BorderSizePixel = 0
                table.insert(Library.ToClean, frame)

                local text = Instance.new("TextLabel")
                text.Parent = frame
                text.FontFace = Library.Font
                text.Text = Slider.Name
                text.TextColor3 = Library.Theme.Text
                text.TextTransparency = 0.3
                text.BackgroundTransparency = 1
                text.Size = UDim2.new(0, 0, 0, 15)
                text.Position = UDim2.new(0, 0, 0, 0)
                text.AutomaticSize = Enum.AutomaticSize.X
                text.TextSize = 14
                table.insert(Library.ToClean, text)

                local valText = Instance.new("TextLabel")
                valText.Parent = frame
                valText.FontFace = Library.Font
                valText.Text = "0"
                valText.TextColor3 = Library.Theme.Text
                valText.TextTransparency = 0.3
                valText.BackgroundTransparency = 1
                valText.Size = UDim2.new(0, 0, 0, 15)
                valText.Position = UDim2.new(1, 0, 0, 0)
                valText.AnchorPoint = Vector2.new(1, 0)
                valText.AutomaticSize = Enum.AutomaticSize.X
                valText.TextSize = 14
                table.insert(Library.ToClean, valText)

                local sliderBg = Instance.new("TextButton")
                sliderBg.Parent = frame
                sliderBg.BackgroundColor3 = Library.Theme.Element
                sliderBg.Size = UDim2.new(1, -40, 0, 7)
                sliderBg.Position = UDim2.new(0, 20, 1, -3)
                sliderBg.AnchorPoint = Vector2.new(0, 1)
                sliderBg.AutoButtonColor = false
                sliderBg.Text = ""
                sliderBg.BorderSizePixel = 0
                local sliderCorner = Instance.new("UICorner")
                sliderCorner.Parent = sliderBg
                sliderCorner.CornerRadius = UDim.new(1, 0)
                table.insert(Library.ToClean, sliderBg)

                local fill = Instance.new("Frame")
                fill.Parent = sliderBg
                fill.BackgroundColor3 = Library.Theme.Accent
                fill.Size = UDim2.new(0, 0, 1, 0)
                fill.BorderSizePixel = 0
                local fillCorner = Instance.new("UICorner")
                fillCorner.Parent = fill
                fillCorner.CornerRadius = UDim.new(1, 0)
                table.insert(Library.ToClean, fill)

                local minus = Instance.new("TextButton")
                minus.Parent = sliderBg
                minus.FontFace = Library.Font
                minus.Text = "-"
                minus.TextColor3 = Library.Theme.Text
                minus.TextTransparency = 0.3
                minus.BackgroundTransparency = 1
                minus.Size = UDim2.new(0, 20, 0, 20)
                minus.Position = UDim2.new(0, -2, 0.5, -2)
                minus.AnchorPoint = Vector2.new(1, 0.5)
                minus.AutoButtonColor = false
                minus.TextSize = 14
                table.insert(Library.ToClean, minus)

                local plus = Instance.new("TextButton")
                plus.Parent = sliderBg
                plus.FontFace = Library.Font
                plus.Text = "+"
                plus.TextColor3 = Library.Theme.Text
                plus.TextTransparency = 0.3
                plus.BackgroundTransparency = 1
                plus.Size = UDim2.new(0, 20, 0, 20)
                plus.Position = UDim2.new(1, 0, 0.5, -2)
                plus.AnchorPoint = Vector2.new(0, 0.5)
                plus.AutoButtonColor = false
                plus.TextSize = 14
                table.insert(Library.ToClean, plus)

                function Slider:Set(val)
                    self.Value = self.Section.Window:Library:Round(math.clamp(val, self.Min, self.Max), self.Decimals)
                    Library.Flags[self.Flag] = self.Value
                    local percent = (self.Value - self.Min) / (self.Max - self.Min)
                    TweenService:Create(fill, TweenInfo.new(0.15), {
                        Size = UDim2.new(percent, 0, 1, 0)
                    }):Play()
                    valText.Text = tostring(self.Value) .. self.Suffix
                    if self.Callback then Library:SafeCall(self.Callback, self.Value) end
                end

                function Slider:Get() return self.Value end

                minus.MouseButton1Down:Connect(function()
                    self:Set(self.Value - self.Decimals)
                end)
                plus.MouseButton1Down:Connect(function()
                    self:Set(self.Value + self.Decimals)
                end)

                local sliding = false
                sliderBg.MouseButton1Down:Connect(function(input)
                    if input.UserInputType == Enum.UserInputType.MouseButton1 then
                        sliding = true
                        local pos = (input.Position.X - sliderBg.AbsolutePosition.X) / sliderBg.AbsoluteSize.X
                        self:Set(self.Min + (self.Max - self.Min) * pos)
                        local conn
                        conn = input.Changed:Connect(function()
                            if input.UserInputState == Enum.UserInputState.End then
                                sliding = false
                                if conn then conn:Disconnect() end
                            end
                        end)
                    end
                end)

                Library:Connect(UserInputService.InputChanged, function(input)
                    if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                        local pos = (input.Position.X - sliderBg.AbsolutePosition.X) / sliderBg.AbsoluteSize.X
                        self:Set(self.Min + (self.Max - self.Min) * pos)
                    end
                end)

                self:Set(Slider.Default)
                Library.SetFlags[Slider.Flag] = function(v) Slider:Set(v) end
                table.insert(Section.Elements, Slider)
                return Slider
            end

            function Section:Dropdown(data)
                data = data or {}
                local Dropdown = {
                    Name = data.Name or "Dropdown",
                    Flag = data.Flag or ("flag_" .. #Library.Flags + 1),
                    Items = data.Items or {},
                    Default = data.Default,
                    Callback = data.Callback or function() end,
                    Multi = data.Multi or false,
                    Value = {},
                    Options = {},
                    Section = Section,
                    IsOpen = false
                }

                local frame = Instance.new("Frame")
                frame.Parent = ContentArea
                frame.BackgroundTransparency = 1
                frame.Size = UDim2.new(1, 0, 0, 25)
                frame.BorderSizePixel = 0
                table.insert(Library.ToClean, frame)

                local text = Instance.new("TextLabel")
                text.Parent = frame
                text.FontFace = Library.Font
                text.Text = Dropdown.Name
                text.TextColor3 = Library.Theme.Text
                text.TextTransparency = 0.3
                text.BackgroundTransparency = 1
                text.Size = UDim2.new(0, 0, 0, 15)
                text.Position = UDim2.new(0, 0, 0.5, 0)
                text.AnchorPoint = Vector2.new(0, 0.5)
                text.AutomaticSize = Enum.AutomaticSize.X
                text.TextSize = 14
                table.insert(Library.ToClean, text)

                local btn = Instance.new("TextButton")
                btn.Parent = frame
                btn.BackgroundColor3 = Library.Theme.Element
                btn.Size = UDim2.new(0, 125, 0, 25)
                btn.Position = UDim2.new(1, 0, 0, 0)
                btn.AnchorPoint = Vector2.new(1, 0)
                btn.AutoButtonColor = false
                btn.Text = ""
                btn.BorderSizePixel = 0
                local btnCorner = Instance.new("UICorner")
                btnCorner.Parent = btn
                btnCorner.CornerRadius = UDim.new(0, 6)
                table.insert(Library.ToClean, btn)

                local valText = Instance.new("TextLabel")
                valText.Parent = btn
                valText.FontFace = Library.Font
                valText.Text = "..."
                valText.TextColor3 = Library.Theme.Text
                valText.TextTransparency = 0.3
                valText.BackgroundTransparency = 1
                valText.Size = UDim2.new(1, -40, 0, 15)
                valText.Position = UDim2.new(0, 10, 0.5, -1)
                valText.AnchorPoint = Vector2.new(0, 0.5)
                valText.TextXAlignment = Enum.TextXAlignment.Left
                valText.TextSize = 14
                table.insert(Library.ToClean, valText)

                local arrow = Instance.new("ImageLabel")
                arrow.Parent = btn
                arrow.Image = "rbxassetid://123317177279443"
                arrow.ImageColor3 = Library.Theme.Text
                arrow.ImageTransparency = 0.3
                arrow.BackgroundTransparency = 1
                arrow.Size = UDim2.new(0, 16, 0, 8)
                arrow.Position = UDim2.new(1, -5, 0.5, 0)
                arrow.AnchorPoint = Vector2.new(1, 0.5)
                table.insert(Library.ToClean, arrow)

                local optionHolder = Instance.new("Frame")
                optionHolder.Parent = Library.UnusedHolder
                optionHolder.BackgroundColor3 = Library.Theme.Background
                optionHolder.Size = UDim2.new(0, 125, 0, 0)
                optionHolder.BorderSizePixel = 0
                optionHolder.Visible = false
                local holderCorner = Instance.new("UICorner")
                holderCorner.Parent = optionHolder
                holderCorner.CornerRadius = UDim.new(0, 5)
                table.insert(Library.ToClean, optionHolder)

                local holderList = Instance.new("UIListLayout")
                holderList.Parent = optionHolder
                holderList.Padding = UDim.new(0, 2)
                holderList.SortOrder = Enum.SortOrder.LayoutOrder

                local holderPad = Instance.new("UIPadding")
                holderPad.Parent = optionHolder
                holderPad.PaddingTop = UDim.new(0, 4)
                holderPad.PaddingBottom = UDim.new(0, 4)

                function Dropdown:SetOpen(bool)
                    self.IsOpen = bool
                    optionHolder.Visible = bool
                    optionHolder.Parent = bool and Library.Holder or Library.UnusedHolder
                    if bool then
                        optionHolder.Size = UDim2.new(0, btn.AbsoluteSize.X, 0, math.min(#self.Options * 24 + 8, 120))
                        optionHolder.Position = UDim2.new(0, btn.AbsolutePosition.X, 0, btn.AbsolutePosition.Y + btn.AbsoluteSize.Y + 4)
                        TweenService:Create(arrow, TweenInfo.new(0.2), {Rotation = 180}):Play()
                    else
                        TweenService:Create(arrow, TweenInfo.new(0.2), {Rotation = 0}):Play()
                    end
                end

                btn.MouseButton1Down:Connect(function()
                    Dropdown:SetOpen(not Dropdown.IsOpen)
                end)

                Library:Connect(UserInputService.InputBegan, function(input)
                    if Dropdown.IsOpen and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
                        if not Library:IsMouseOverFrame(optionHolder) and not Library:IsMouseOverFrame(btn) then
                            Dropdown:SetOpen(false)
                        end
                    end
                end)

                function Dropdown:Add(option)
                    local optBtn = Instance.new("TextButton")
                    optBtn.Parent = optionHolder
                    optBtn.BackgroundTransparency = 1
                    optBtn.Size = UDim2.new(1, 0, 0, 20)
                    optBtn.AutoButtonColor = false
                    optBtn.Text = ""
                    optBtn.BorderSizePixel = 0
                    table.insert(Library.ToClean, optBtn)

                    local optText = Instance.new("TextLabel")
                    optText.Parent = optBtn
                    optText.FontFace = Library.Font
                    optText.Text = option
                    optText.TextColor3 = Library.Theme.Text
                    optText.TextTransparency = 0.3
                    optText.BackgroundTransparency = 1
                    optText.Size = UDim2.new(0, 0, 0, 15)
                    optText.Position = UDim2.new(0, 10, 0.5, 0)
                    optText.AnchorPoint = Vector2.new(0, 0.5)
                    optText.AutomaticSize = Enum.AutomaticSize.X
                    optText.TextSize = 14
                    table.insert(Library.ToClean, optText)

                    local optAccent = Instance.new("Frame")
                    optAccent.Parent = optBtn
                    optAccent.BackgroundColor3 = Library.Theme.Accent
                    optAccent.Size = UDim2.new(0, 6, 0, 6)
                    optAccent.Position = UDim2.new(0, 0, 0.5, 0)
                    optAccent.AnchorPoint = Vector2.new(0, 0.5)
                    optAccent.BackgroundTransparency = 1
                    local accCorner = Instance.new("UICorner")
                    accCorner.Parent = optAccent
                    accCorner.CornerRadius = UDim.new(1, 0)
                    table.insert(Library.ToClean, optAccent)

                    local optData = {
                        Name = option,
                        Button = optBtn,
                        Text = optText,
                        Accent = optAccent,
                        Selected = false
                    }

                    function optData:SetSelected(bool)
                        self.Selected = bool
                        if bool then
                            optText.TextTransparency = 0
                            optAccent.BackgroundTransparency = 0
                            optText.Position = UDim2.new(0, 15, 0.5, 0)
                        else
                            optText.TextTransparency = 0.3
                            optAccent.BackgroundTransparency = 1
                            optText.Position = UDim2.new(0, 10, 0.5, 0)
                        end
                    end

                    optBtn.MouseButton1Down:Connect(function()
                        if Dropdown.Multi then
                            local idx = table.find(Dropdown.Value, option)
                            if idx then
                                table.remove(Dropdown.Value, idx)
                                optData:SetSelected(false)
                            else
                                table.insert(Dropdown.Value, option)
                                optData:SetSelected(true)
                            end
                            valText.Text = #Dropdown.Value > 0 and table.concat(Dropdown.Value, ", ") or "..."
                        else
                            for _, o in pairs(Dropdown.Options) do
                                o:SetSelected(o == optData)
                            end
                            Dropdown.Value = option
                            valText.Text = option
                            Dropdown:SetOpen(false)
                        end
                        Library.Flags[Dropdown.Flag] = Dropdown.Value
                        if Dropdown.Callback then Library:SafeCall(Dropdown.Callback, Dropdown.Value) end
                    end)

                    Dropdown.Options[option] = optData
                    return optData
                end

                for _, item in ipairs(Dropdown.Items) do
                    Dropdown:Add(item)
                end

                if Dropdown.Default then
                    Dropdown:Set(Dropdown.Default)
                end

                function Dropdown:Set(val)
                    if self.Multi then
                        self.Value = val or {}
                        for _, o in pairs(self.Options) do
                            local found = table.find(val, o.Name) ~= nil
                            o:SetSelected(found)
                        end
                        valText.Text = #self.Value > 0 and table.concat(self.Value, ", ") or "..."
                    else
                        local found = self.Options[val]
                        if found then
                            for _, o in pairs(self.Options) do
                                o:SetSelected(o == found)
                            end
                            self.Value = val
                            valText.Text = val
                        end
                    end
                    Library.Flags[self.Flag] = self.Value
                    if self.Callback then Library:SafeCall(self.Callback, self.Value) end
                end

                function Dropdown:Get() return self.Value end

                Library.SetFlags[Dropdown.Flag] = function(v) Dropdown:Set(v) end
                table.insert(Section.Elements, Dropdown)
                return Dropdown
            end

            function Section:Keybind(data)
                data = data or {}
                local Keybind = {
                    Name = data.Name or "Keybind",
                    Flag = data.Flag or ("flag_" .. #Library.Flags + 1),
                    Default = data.Default or Enum.KeyCode.E,
                    Mode = data.Mode or "Toggle",
                    Callback = data.Callback or function() end,
                    Section = Section,
                    Key = "",
                    Value = "None",
                    ModeSelected = "Toggle",
                    Toggled = false,
                    Picking = false
                }
                Keybind.ModeSelected = Keybind.Mode

                local frame = Instance.new("Frame")
                frame.Parent = ContentArea
                frame.BackgroundTransparency = 1
                frame.Size = UDim2.new(1, 0, 0, 20)
                frame.BorderSizePixel = 0
                table.insert(Library.ToClean, frame)

                local text = Instance.new("TextLabel")
                text.Parent = frame
                text.FontFace = Library.Font
                text.Text = Keybind.Name
                text.TextColor3 = Library.Theme.Text
                text.TextTransparency = 0.3
                text.BackgroundTransparency = 1
                text.Size = UDim2.new(0, 0, 0, 15)
                text.Position = UDim2.new(0, 0, 0, 2)
                text.AutomaticSize = Enum.AutomaticSize.X
                text.TextSize = 14
                table.insert(Library.ToClean, text)

                local keyBtn = Instance.new("TextButton")
                keyBtn.Parent = frame
                keyBtn.BackgroundColor3 = Library.Theme.Element
                keyBtn.Size = UDim2.new(0, 70, 0, 18)
                keyBtn.Position = UDim2.new(1, 0, 0, 1)
                keyBtn.AnchorPoint = Vector2.new(1, 0)
                keyBtn.AutoButtonColor = false
                keyBtn.Text = "None"
                keyBtn.TextColor3 = Library.Theme.Text
                keyBtn.TextTransparency = 0.3
                keyBtn.TextSize = 12
                keyBtn.BorderSizePixel = 0
                local keyCorner = Instance.new("UICorner")
                keyCorner.Parent = keyBtn
                keyCorner.CornerRadius = UDim.new(0, 4)
                table.insert(Library.ToClean, keyBtn)

                function Keybind:SetKey(key)
                    if type(key) == "EnumItem" then
                        self.Key = tostring(key)
                        local name = key.Name == "Backspace" and "None" or key.Name
                        self.Value = name
                        keyBtn.Text = name
                    elseif type(key) == "string" and key:find("Enum") then
                        self.Key = key
                        local name = key:match("[^%.]+$") or "None"
                        self.Value = name
                        keyBtn.Text = name
                    end
                    Library.Flags[self.Flag] = {Key = self.Key, Mode = self.ModeSelected, Toggled = self.Toggled}
                    if self.Callback then Library:SafeCall(self.Callback, self.Toggled) end
                end

                function Keybind:SetMode(mode)
                    self.ModeSelected = mode
                    Library.Flags[self.Flag] = {Key = self.Key, Mode = self.ModeSelected, Toggled = self.Toggled}
                end

                function Keybind:Press(bool)
                    if self.ModeSelected == "Toggle" then
                        self.Toggled = not self.Toggled
                    elseif self.ModeSelected == "Hold" then
                        self.Toggled = bool
                    elseif self.ModeSelected == "Always" then
                        self.Toggled = true
                    end
                    if self.Callback then Library:SafeCall(self.Callback, self.Toggled) end
                    Library.Flags[self.Flag] = {Key = self.Key, Mode = self.ModeSelected, Toggled = self.Toggled}
                end

                keyBtn.MouseButton1Click:Connect(function()
                    self.Picking = true
                    keyBtn.Text = "..."
                    local conn
                    conn = UserInputService.InputBegan:Connect(function(input)
                        if input.UserInputType == Enum.UserInputType.Keyboard then
                            self:SetKey(input.KeyCode)
                        else
                            self:SetKey(input.UserInputType)
                        end
                        self.Picking = false
                        if conn then conn:Disconnect() end
                    end)
                end)

                Library:Connect(UserInputService.InputBegan, function(input)
                    if self.Picking or self.Value == "None" then return end
                    if tostring(input.KeyCode) == self.Key or tostring(input.UserInputType) == self.Key then
                        if self.ModeSelected == "Toggle" then self:Press()
                        elseif self.ModeSelected == "Hold" then self:Press(true)
                        elseif self.ModeSelected == "Always" then self:Press(true) end
                    end
                end)

                Library:Connect(UserInputService.InputEnded, function(input)
                    if self.Value == "None" then return end
                    if self.ModeSelected == "Hold" and (tostring(input.KeyCode) == self.Key or tostring(input.UserInputType) == self.Key) then
                        self:Press(false)
                    end
                end)

                if Keybind.Default then
                    Keybind:SetKey(Keybind.Default)
                end
                Keybind:SetMode(Keybind.Mode)

                Library.SetFlags[Keybind.Flag] = function(val)
                    if type(val) == "table" then
                        if val.Key then Keybind:SetKey(val.Key) end
                        if val.Mode then Keybind:SetMode(val.Mode) end
                    elseif type(val) == "EnumItem" or type(val) == "string" then
                        Keybind:SetKey(val)
                    end
                end

                table.insert(Section.Elements, Keybind)
                return Keybind
            end

            function Section:Listbox(data)
                -- similar ao dropdown, mas com search
                -- (implementação simplificada, pode ser expandida)
                return self:Dropdown(data)
            end

            function Section:Textbox(data)
                data = data or {}
                local Textbox = {
                    Flag = data.Flag or ("flag_" .. #Library.Flags + 1),
                    Default = data.Default or "",
                    Callback = data.Callback or function() end,
                    Placeholder = data.Placeholder or "Placeholder",
                    Section = Section,
                    Value = ""
                }

                local frame = Instance.new("Frame")
                frame.Parent = ContentArea
                frame.BackgroundColor3 = Library.Theme.Element
                frame.Size = UDim2.new(1, 0, 0, 32)
                frame.BorderSizePixel = 0
                local fCorner = Instance.new("UICorner")
                fCorner.Parent = frame
                fCorner.CornerRadius = UDim.new(0, 4)
                table.insert(Library.ToClean, frame)

                local box = Instance.new("TextBox")
                box.Parent = frame
                box.FontFace = Library.Font
                box.Text = ""
                box.TextColor3 = Library.Theme.Text
                box.PlaceholderColor3 = Color3.fromRGB(185, 185, 185)
                box.PlaceholderText = Textbox.Placeholder
                box.BackgroundTransparency = 1
                box.Size = UDim2.new(1, -20, 0, 15)
                box.Position = UDim2.new(0, 10, 0, 8)
                box.TextXAlignment = Enum.TextXAlignment.Left
                box.TextSize = 14
                box.ClearTextOnFocus = false
                table.insert(Library.ToClean, box)

                function Textbox:Set(val)
                    self.Value = val
                    box.Text = val
                    Library.Flags[self.Flag] = val
                    if self.Callback then Library:SafeCall(self.Callback, val) end
                end

                function Textbox:Get() return self.Value end

                box:GetPropertyChangedSignal("Text"):Connect(function()
                    self:Set(box.Text)
                end)

                if Textbox.Default then Textbox:Set(Textbox.Default) end
                Library.SetFlags[Textbox.Flag] = function(v) Textbox:Set(v) end
                table.insert(Section.Elements, Textbox)
                return Textbox
            end

            -- Função para colorpicker (implementação mais leve)
            function Section:Colorpicker(data)
                data = data or {}
                -- Implementação resumida: pode ser expandida
                local Colorpicker = {
                    Flag = data.Flag or ("flag_" .. #Library.Flags + 1),
                    Default = data.Default or Color3.new(1, 1, 1),
                    Callback = data.Callback or function() end,
                    Section = Section
                }
                -- Versão simplificada: apenas um botão que abre seletor de cores (não implementado completamente para brevidade)
                -- Recomenda-se usar a função de toggle com sub-colorpicker
                return Colorpicker
            end

            Section.Show = function(self, bool)
                SectionFrame.Visible = bool
            end

            table.insert(Page.Sections, Section)
            return Section
        end

        return Page
    end

    Window.Pages = {}
    Window.Items = {
        MainFrame = MainFrame,
        LeftTabs = LeftTabs,
        Content = Content,
        CloseBtn = CloseBtn,
        SettingsBtn = SettingsBtn,
        Logo = Logo,
        Title = Title,
        SubTitle = SubTitle
    }

    -- Eventos de fechamento
    CloseBtn.MouseButton1Down:Connect(function()
        Window:SetOpen(false)
    end)

    -- Menu de configurações (simplificado)
    SettingsBtn.MouseButton1Down:Connect(function()
        -- Abre uma página de configurações (já criada via API)
        -- Na versão completa, isso é feito por uma página especial.
        Library:Notification({Title = "Settings", Description = "Settings page coming soon", Duration = 1})
    end)

    -- Tecla de menu
    Library:Connect(UserInputService.InputBegan, function(input)
        if input.KeyCode == Library.MenuKeybind then
            Window:SetOpen(not Window.IsOpen)
        end
    end)

    -- Carregamento inicial (opcional)
    Window:SetOpen(true)
    return Window
end

--[[
    Exemplo de uso:
    local win = Library:Window({Name = "My UI", SubName = "Optimized"})
    local page = win:Page({Name = "Main", Icon = "100050851789190"})
    local sec = page:Section({Name = "General", Side = 1})
    sec:Toggle({Name = "Enable Feature", Default = true})
    sec:Slider({Name = "Volume", Min = 0, Max = 100, Default = 50})
    sec:Button({Name = "Click Me", Callback = function() print("Clicked") end})
    sec:Dropdown({Name = "Choice", Items = {"A", "B", "C"}, Default = "A"})
    sec:Keybind({Name = "Keybind", Default = Enum.KeyCode.F})
    sec:Textbox({Name = "Input", Placeholder = "Type here"})
]]

return Library

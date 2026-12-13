-- Step 10 of 12: StarterPlayerScripts/Client/UI (ModuleScript)
do
	local parent = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
	for _, folderName in { "Client" } do
		local f = parent:FindFirstChild(folderName)
		if not f then
			f = Instance.new("Folder")
			f.Name = folderName
			f.Parent = parent
		end
		parent = f
	end
	local old = parent:FindFirstChild("UI")
	if old then old:Destroy() end
	local s = Instance.new("ModuleScript")
	s.Name = "UI"
	s.Source = [===[
--!nonstrict
-- Tiny helpers for building the UI in code (no Studio GUI editing needed).

local UI = {}

UI.Colors = {
	Bg = Color3.fromRGB(28, 36, 58),
	Panel = Color3.fromRGB(40, 52, 82),
	Row = Color3.fromRGB(55, 70, 108),
	Gold = Color3.fromRGB(255, 200, 50),
	Gem = Color3.fromRGB(90, 220, 255),
	Green = Color3.fromRGB(70, 200, 90),
	Red = Color3.fromRGB(220, 70, 70),
	Purple = Color3.fromRGB(150, 90, 230),
	Blue = Color3.fromRGB(60, 130, 230),
	Text = Color3.fromRGB(255, 255, 255),
	Muted = Color3.fromRGB(180, 190, 210),
	Disabled = Color3.fromRGB(90, 95, 110),
}

local function round(inst: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 10)
	c.Parent = inst
end
UI.Round = round

local function stroke(inst: Instance, thickness: number?, color: Color3?)
	local s = Instance.new("UIStroke")
	s.Thickness = thickness or 2
	s.Color = color or Color3.fromRGB(10, 14, 25)
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
end
UI.Stroke = stroke

function UI.Frame(parent: Instance, props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = UI.Colors.Panel
	for k, v in props do
		(f :: any)[k] = v
	end
	f.Parent = parent
	return f
end

function UI.Label(parent: Instance, text: string, props: { [string]: any }?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextColor3 = UI.Colors.Text
	l.TextScaled = true
	l.Text = text
	l.Size = UDim2.fromScale(1, 1)
	local ts = Instance.new("UIStroke")
	ts.Thickness = 1.5
	ts.Color = Color3.fromRGB(10, 14, 25)
	ts.Parent = l
	for k, v in (props or {}) :: { [string]: any } do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

function UI.Button(parent: Instance, text: string, color: Color3, onClick: () -> (), props: { [string]: any }?): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.BackgroundColor3 = color
	b.BorderSizePixel = 0
	b.Font = Enum.Font.FredokaOne
	b.TextColor3 = UI.Colors.Text
	b.TextScaled = true
	b.Text = text
	round(b, 8)
	stroke(b, 2)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = b
	local ts = Instance.new("UIStroke")
	ts.Thickness = 1.5
	ts.Color = Color3.fromRGB(10, 14, 25)
	ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	ts.Parent = b
	for k, v in (props or {}) :: { [string]: any } do
		(b :: any)[k] = v
	end
	b.Activated:Connect(onClick)
	b.Parent = parent
	return b
end

function UI.List(parent: Instance, padding: number?, horizontal: boolean?): UIListLayout
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, padding or 6)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	if horizontal then
		l.FillDirection = Enum.FillDirection.Horizontal
	end
	l.Parent = parent
	return l
end

function UI.Clear(container: Instance)
	for _, c in container:GetChildren() do
		if not c:IsA("UIListLayout") and not c:IsA("UIPadding") and not c:IsA("UIGridLayout") then
			c:Destroy()
		end
	end
end

return UI
]===]
	s.Parent = parent
	print("Created StarterPlayerScripts/Client/UI")
end

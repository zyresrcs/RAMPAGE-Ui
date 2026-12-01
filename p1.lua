--[[
	RAMPAGEUILIBRARY
	Dark translucent UI library for Roblox (Luau).

	Hierarchy:
		Library -> Window -> Tab -> Page (sub-tab) -> Section -> Elements

	Quick start:
		local Library = loadstring(game:HttpGet("URL_RAW"))()
		local Window  = Library:CreateWindow({ Name = "RAMPAGE", Title = "RAMPAGE", Theme = "Default" })
		local Tab     = Window:AddTab("Settings", { Icon = "rbxassetid://0" })
		local Page    = Tab:AddPage("Audio", { Columns = 2 })
		local Section = Page:AddSection("Ray", { Column = 1, Collapsible = true })

	Library:
		CreateWindow(opts)        opts: Name, Title, Size, ToggleKey, Theme (name or table), Resizable, ConfigFolder
		Notify(opts)              opts: Title, Content, Duration, Type ("info"|"success"|"warning"|"error")
		Dialog(opts)              opts: Title, Content, Buttons = { { Text, Callback } }
		CreateWatermark(opts)     opts: Text -> { SetText, SetVisible, Destroy }
		Unload()                  Destroys every window, notification, dialog and watermark
		Themes / Theme            Preset table / the active theme table

	Window: AddTab, AddConfigTab, SelectTab, SetTitle, SetVisible, Destroy,
	        GetConfig, ApplyConfig, SaveConfig, LoadConfig, DeleteConfig, ListConfigs
	Tab:    AddPage(name, { Columns }), AddSection(title, opts)   (shortcut that uses a default "MAIN" page)
	Page:   AddSection(title, { Column, Collapsible, Collapsed })

	Elements (created from a Section). Every element accepts: Name, Flag (config key), Tooltip, Callback.
		AddLabel(text)                 AddParagraph({ Title, Content })     AddDivider(text)
		AddToggle({ Default })         AddSegmented({ Options, Default })   AddSlider({ Min, Max, Default, Increment, Suffix })
		AddButton({ Text })            AddKeybind({ Default, Mode, OnChanged })
		AddDropdown({ Options, Default, Multi, Search, MaxVisible })        AddList({ Items, Default, Multi, Height })
		AddTextBox({ Default, Placeholder, Numeric, Min, Max, ClearOnFocus })
		AddColorPicker({ Default })    AddProgressBar({ Min, Max, Default, Text })
		AddImage({ Image, Height })    AddViewport({ Height, Model, Spin, SpinSpeed, FieldOfView })
		AddGraph({ Height, MaxPoints, Min, Max, Suffix })
	All elements return an object with :Set / :Get (where relevant), :SetVisible(bool) and :Destroy().
]]

-- Services
local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")
local RunService       = game:GetService("RunService")
local HttpService      = game:GetService("HttpService")
local Stats            = game:GetService("Stats")

local Library = { Windows = {}, Extras = {}, Version = "2.0" }
Library.__index = Library

-- Theme presets. CreateWindow({ Theme = "Crimson" }) copies a preset into the active Theme table.
Library.Themes = {
	Default = {
		Background = Color3.fromRGB(18, 20, 22), Row = Color3.fromRGB(28, 31, 34), RowAlt = Color3.fromRGB(36, 40, 44),
		Stroke = Color3.fromRGB(70, 75, 80), Text = Color3.fromRGB(235, 235, 235), TextDim = Color3.fromRGB(140, 145, 150),
		Accent = Color3.fromRGB(34, 160, 70), Off = Color3.fromRGB(45, 48, 52),
		Selected = Color3.fromRGB(255, 255, 255), OnSelected = Color3.fromRGB(0, 0, 0),
	},
	Crimson = {
		Background = Color3.fromRGB(20, 16, 17), Row = Color3.fromRGB(32, 26, 28), RowAlt = Color3.fromRGB(44, 34, 37),
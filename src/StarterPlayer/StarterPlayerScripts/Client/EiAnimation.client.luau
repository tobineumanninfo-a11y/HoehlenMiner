--[[
	EI ÖFFNEN ANIMATION  (Client)  –  "Tippe zum Öffnen"-Version
	============================================================
	Wohin?   StarterPlayer > StarterPlayerScripts  ->  LocalScript

	Ablauf:
	  1. Ein weißes Ei fliegt groß vor die Kamera, hinten leuchten Lichtstrahlen
	  2. "Tippe zum Öffnen!" – jeder Klick/Tipp lässt das Ei hüpfen und wackeln,
	     die Strahlen blitzen auf und die Schrift wird immer gelber
	  3. Nach genug Klicks zieht sich das Ei zu einem hellen Stern zusammen -> Blitz
	  4. Ein Frosch, Hund oder eine Katze springt raus (mit Konfetti)
	  5. Nach ein paar Sekunden oder per Klick wird alles ausgeblendet

	Eigene Modelle (optional):
	  ReplicatedStorage > Ordner "Eier" / "Pets" > Model mit passendem Namen.
	  Sonst werden ein weißes Standard-Ei und Frosch/Hund/Katze aus Teilen gebaut.

	Im HöhlenMiner angeschlossen an Remotes.EggHatched (eggName, petName) vom PetService:
	  Ei bekommt die Farbe aus PetConfig.Eggs, das Pet-Modell kommt aus ReplicatedStorage.PetModels.
	  Ersetzt den alten EggHatchController (der ist nur deaktiviert).
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

------------------------------------------------------------------ EINSTELLUNGEN
local EINSTELLUNGEN = {
	KlicksZumOeffnen = 3,       -- wie oft man tippen muss
	AutoTippNach = 2.5,         -- tippt automatisch, wenn der Spieler so lange nichts macht
	AnzeigeDauer = 3.5,         -- Sekunden, die das Pet gezeigt wird
	Abdunkeln = 0,              -- 0 = Welt bleibt sichtbar (wie im Video), 0.5 = halb dunkel
	SpielerEinfrieren = true,
	EiFarbe = Color3.fromRGB(250, 250, 250),
	StrahlenFarbe = Color3.fromRGB(170, 240, 255), -- hellblaue Lichtstrahlen

	-- Sound-IDs eintragen (z. B. "rbxassetid://1234567"). Leer = kein Sound.
	Sounds = {
		Tipp = "",
		Aufplatzen = "",
		Erscheinen = "",
	},
}

local PET_FARBEN = {
	Frosch = Color3.fromRGB(110, 205, 90),
	Hund   = Color3.fromRGB(225, 170, 110),
	Katze  = Color3.fromRGB(245, 160, 70),
}

------------------------------------------------------------------ HILFSFUNKTIONEN

local function animiere(dauer, stil, richtung, beiUpdate)
	local start = os.clock()
	while true do
		local t = math.clamp((os.clock() - start) / dauer, 0, 1)
		beiUpdate(TweenService:GetValue(t, stil, richtung), t)
		if t >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end
end

local function tween(objekt, dauer, ziel, stil, richtung)
	local tw = TweenService:Create(
		objekt,
		TweenInfo.new(dauer, stil or Enum.EasingStyle.Quad, richtung or Enum.EasingDirection.Out),
		ziel
	)
	tw:Play()
	return tw
end

local function spieleSound(id, lautstaerke, tonhoehe)
	if not id or id == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = lautstaerke or 0.6
	sound.PlaybackSpeed = tonhoehe or 1
	sound.Parent = SoundService
	sound:Play()
	Debris:AddItem(sound, 6)
end

local function teil(groesse, farbe, cf, kugelform, klasse)
	local p = Instance.new(klasse or "Part")
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.Size = groesse
	p.Color = farbe
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = cf
	if kugelform then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	return p
end

local function kugel(model, groesse, farbe, cf)
	local p = teil(groesse, farbe, cf, true)
	p.Parent = model
	return p
end

-- Dreieckiges Ohr aus zwei Keilen (für die Katze). cf = Mitte des Ohrs.
local function dreieck(model, cf, breite, hoehe, dicke, farbe)
	local halb = breite / 2
	local links = teil(Vector3.new(dicke, hoehe, halb), farbe,
		cf * CFrame.new(-halb / 2, 0, 0) * CFrame.Angles(0, math.rad(90), 0), false, "WedgePart")
	local rechts = teil(Vector3.new(dicke, hoehe, halb), farbe,
		cf * CFrame.new(halb / 2, 0, 0) * CFrame.Angles(0, math.rad(-90), 0), false, "WedgePart")
	links.Parent = model
	rechts.Parent = model
end

------------------------------------------------------------------ MODELLE

local function standardEi(farbe)
	local model = Instance.new("Model")
	model.Name = "StandardEi"
	local schale = kugel(model, Vector3.new(4, 5.2, 4), farbe or EINSTELLUNGEN.EiFarbe, CFrame.new())
	schale.Name = "Schale"
	model.PrimaryPart = schale
	return model
end

-- Alle Pets schauen Richtung +Z (zur Kamera)
local SCHWARZ = Color3.fromRGB(25, 25, 35)
local WEISS = Color3.new(1, 1, 1)
local ROSA = Color3.fromRGB(255, 140, 160)

local function augen(model, x, y, z, groesse)
	for _, s in ipairs({ -1, 1 }) do
		kugel(model, groesse, SCHWARZ, CFrame.new(s * x, y, z))
		kugel(model, groesse * 0.3, WEISS, CFrame.new(s * x + 0.1, y + groesse.Y * 0.2, z + groesse.Z * 0.45))
	end
end

local function baueFrosch()
	local m = Instance.new("Model")
	local gruen = PET_FARBEN.Frosch
	local koerper = kugel(m, Vector3.new(4, 2.8, 3.6), gruen, CFrame.new())
	kugel(m, Vector3.new(2.6, 1.6, 0.5), Color3.fromRGB(205, 240, 165), CFrame.new(0, -0.45, 1.5)) -- Bauch
	for _, s in ipairs({ -1, 1 }) do
		kugel(m, Vector3.new(1.4, 1.4, 1.4), gruen, CFrame.new(s * 0.95, 1.3, 0.5))            -- Augenhügel
		kugel(m, Vector3.new(1.1, 1.1, 0.5), WEISS, CFrame.new(s * 0.95, 1.38, 1.05))          -- Augapfel
		kugel(m, Vector3.new(0.55, 0.6, 0.3), SCHWARZ, CFrame.new(s * 0.95, 1.38, 1.3))        -- Pupille
		kugel(m, Vector3.new(0.5, 0.3, 0.2), ROSA, CFrame.new(s * 1.35, 0.05, 1.45))           -- Bäckchen
		kugel(m, Vector3.new(1.3, 0.5, 1.1), gruen, CFrame.new(s * 1.3, -1.25, 0.9))           -- Füße
	end
	kugel(m, Vector3.new(1.8, 0.14, 0.15), Color3.fromRGB(40, 90, 40), CFrame.new(0, 0.15, 1.78)) -- Mund
	m.PrimaryPart = koerper
	return m
end

local function baueHund()
	local m = Instance.new("Model")
	local fell = PET_FARBEN.Hund
	local dunkel = Color3.fromRGB(140, 90, 55)
	local kopf = kugel(m, Vector3.new(3.6, 3.4, 3.4), fell, CFrame.new())
	kugel(m, Vector3.new(1.9, 1.3, 1.2), Color3.fromRGB(248, 228, 200), CFrame.new(0, -0.5, 1.45)) -- Schnauze
	kugel(m, Vector3.new(0.65, 0.45, 0.4), SCHWARZ, CFrame.new(0, -0.2, 2.05))                    -- Nase
	kugel(m, Vector3.new(0.45, 0.5, 0.2), ROSA, CFrame.new(0, -1.1, 1.75))                        -- Zunge
	augen(m, 0.7, 0.45, 1.5, Vector3.new(0.5, 0.65, 0.3))
	for _, s in ipairs({ -1, 1 }) do
		kugel(m, Vector3.new(0.9, 2.1, 0.7), dunkel, CFrame.new(s * 1.75, 0.15, 0) * CFrame.Angles(0, 0, s * 0.25)) -- Schlappohren
		kugel(m, Vector3.new(1.1, 0.6, 1.0), fell, CFrame.new(s * 0.8, -1.55, 0.9))                               -- Pfoten
	end
	m.PrimaryPart = kopf
	return m
end

local function baueKatze()
	local m = Instance.new("Model")
	local fell = PET_FARBEN.Katze
	local kopf = kugel(m, Vector3.new(3.8, 3.3, 3.3), fell, CFrame.new())
	kugel(m, Vector3.new(1.5, 0.9, 0.5), WEISS, CFrame.new(0, -0.5, 1.45))           -- Schnäuzchen
	kugel(m, Vector3.new(0.4, 0.28, 0.2), ROSA, CFrame.new(0, -0.18, 1.68))          -- Nase
	augen(m, 0.72, 0.3, 1.5, Vector3.new(0.55, 0.8, 0.3))
	for _, s in ipairs({ -1, 1 }) do
		local ohr = CFrame.new(s * 0.95, 1.6, 0) * CFrame.Angles(0, 0, -s * 0.25)
		dreieck(m, ohr, 1.2, 1.4, 0.35, fell)                                          -- Ohr
		dreieck(m, ohr * CFrame.new(0, -0.1, 0.2), 0.7, 0.9, 0.1, ROSA)                -- Ohr innen
		for i = -1, 1, 2 do                                                            -- Schnurrhaare
			teil(Vector3.new(1.2, 0.06, 0.06), Color3.fromRGB(70, 50, 40),
				CFrame.new(s * 1.35, -0.35 + i * 0.15, 1.3) * CFrame.Angles(0, 0, s * i * 0.12), false).Parent = m
		end
		kugel(m, Vector3.new(1.1, 0.6, 1.0), fell, CFrame.new(s * 0.8, -1.5, 0.9))   -- Pfoten
	end
	m.PrimaryPart = kopf
	return m
end

local PET_BAUER = { Frosch = baueFrosch, Hund = baueHund, Katze = baueKatze }

local function holeModell(ordnerName, name)
	if not name then
		return nil
	end
	local ordner = ReplicatedStorage:FindFirstChild(ordnerName)
	local vorlage = ordner and ordner:FindFirstChild(name)
	if not vorlage then
		return nil
	end
	local kopie = vorlage:Clone()
	if kopie:IsA("BasePart") then
		local m = Instance.new("Model")
		m.Name = name
		kopie.Parent = m
		kopie = m
	end
	if not kopie:IsA("Model") then
		kopie:Destroy()
		return nil
	end
	return kopie
end

local function vorbereiten(model, zielGroesse)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
		elseif d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	model.PrimaryPart = nil
	local cf, groesse = model:GetBoundingBox()
	model.WorldPivot = CFrame.new(cf.Position)
	local groessteSeite = math.max(groesse.X, groesse.Y, groesse.Z)
	if groessteSeite > 0 then
		model:ScaleTo(model:GetScale() * zielGroesse / groessteSeite)
	end
	model:PivotTo(CFrame.new())
	return model:GetScale()
end

------------------------------------------------------------------ BENUTZEROBERFLÄCHE

local function beschriftung(gui, name, posY, hoehe, breite)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, posY)
	label.Size = UDim2.fromScale(breite, hoehe)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = WEISS
	label.Text = ""
	label.ZIndex = 5
	local rand = Instance.new("UIStroke")
	rand.Thickness = 3
	rand.Color = Color3.new(0, 0, 0)
	rand.Parent = label
	local skala = Instance.new("UIScale")
	skala.Parent = label
	label.Parent = gui
	return label
end

local MEHRERE_SEITENVERHAELTNIS = 2.2 -- breite Bühne, wenn mehrere Eier nebeneinander stehen

local function baueGui(mehrere)
	local ui = {}

	local gui = Instance.new("ScreenGui")
	gui.Name = "EiOeffnenGui"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 50
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	ui.gui = gui

	local hintergrund = Instance.new("Frame")
	hintergrund.Size = UDim2.fromScale(1, 1)
	hintergrund.BackgroundColor3 = Color3.new(0, 0, 0)
	hintergrund.BackgroundTransparency = 1
	hintergrund.BorderSizePixel = 0
	hintergrund.Parent = gui
	ui.hintergrund = hintergrund

	local buehne = Instance.new("Frame")
	buehne.AnchorPoint = Vector2.new(0.5, 0.5)
	buehne.Position = UDim2.fromScale(0.5, 0.47)
	buehne.Size = if mehrere then UDim2.fromScale(0.98, 0.8) else UDim2.fromScale(0.85, 0.85)
	buehne.BackgroundTransparency = 1
	buehne.Parent = gui
	local seitenverhaeltnis = Instance.new("UIAspectRatioConstraint")
	seitenverhaeltnis.AspectRatio = if mehrere then MEHRERE_SEITENVERHAELTNIS else 1
	seitenverhaeltnis.Parent = buehne
	ui.buehne = buehne

	-- Lichtstrahlen hinter dem Ei
	local strahlen = Instance.new("CanvasGroup")
	strahlen.AnchorPoint = Vector2.new(0.5, 0.5)
	strahlen.Position = UDim2.fromScale(0.5, 0.5)
	strahlen.Size = UDim2.fromScale(1.4, 1.4)
	strahlen.BackgroundTransparency = 1
	strahlen.GroupTransparency = 1
	strahlen.GroupColor3 = EINSTELLUNGEN.StrahlenFarbe
	strahlen.Parent = buehne
	local strahlenQuadrat = Instance.new("UIAspectRatioConstraint") -- Strahlen bleiben rund, auch auf der breiten Bühne
	strahlenQuadrat.AspectRatio = 1
	strahlenQuadrat.Parent = strahlen
	ui.strahlen = strahlen
	ui.strahlBalken = {}
	for i = 0, 11 do
		local balken = Instance.new("Frame")
		balken.AnchorPoint = Vector2.new(0.5, 0.5)
		balken.Position = UDim2.fromScale(0.5, 0.5)
		balken.Size = UDim2.fromScale(i % 2 == 0 and 0.06 or 0.035, 1)
		balken.Rotation = i * 15
		balken.BackgroundColor3 = WEISS
		balken.BorderSizePixel = 0
		local verlauf = Instance.new("UIGradient")
		verlauf.Rotation = 90
		verlauf.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		})
		verlauf.Parent = balken
		balken.Parent = strahlen
		table.insert(ui.strahlBalken, balken)
	end

	local vp = Instance.new("ViewportFrame")
	vp.AnchorPoint = Vector2.new(0.5, 0.5)
	vp.Position = UDim2.fromScale(0.5, 0.5)
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(180, 180, 190)
	vp.LightColor = Color3.fromRGB(255, 252, 245)
	vp.LightDirection = Vector3.new(-1, -1.5, -1)
	vp.Parent = buehne
	local kamera = Instance.new("Camera")
	kamera.FieldOfView = 40
	kamera.CFrame = CFrame.lookAt(Vector3.new(0, 0, 12), Vector3.zero)
	kamera.Parent = vp
	vp.CurrentCamera = kamera
	ui.vp = vp
	ui.kamera = kamera

	local konfetti = Instance.new("Frame")
	konfetti.Size = UDim2.fromScale(1, 1)
	konfetti.BackgroundTransparency = 1
	konfetti.Parent = gui
	ui.konfetti = konfetti

	ui.tippText = beschriftung(gui, "TippText", 0.5, 0.08, 0.5)
	ui.tippText.Text = "Tippe zum Öffnen!"
	ui.tippText.TextTransparency = 1
	ui.tippText.UIStroke.Transparency = 1

	ui.name = beschriftung(gui, "PetName", 1.2, 0.1, 0.6)
	ui.untertitel = beschriftung(gui, "Untertitel", 1.3, 0.055, 0.4)

	local blitz = Instance.new("Frame")
	blitz.Size = UDim2.fromScale(1, 1)
	blitz.BackgroundColor3 = WEISS
	blitz.BackgroundTransparency = 1
	blitz.BorderSizePixel = 0
	blitz.ZIndex = 10
	blitz.Parent = gui
	ui.blitz = blitz

	return ui
end

------------------------------------------------------------------ EFFEKTE

local function konfettiRegen(container, hauptfarbe)
	local farben = { hauptfarbe, WEISS, Color3.fromRGB(255, 220, 80), EINSTELLUNGEN.StrahlenFarbe, Color3.fromRGB(255, 120, 200) }
	for _ = 1, 40 do
		local k = Instance.new("Frame")
		k.AnchorPoint = Vector2.new(0.5, 0.5)
		k.Position = UDim2.fromScale(0.5, 0.45)
		k.Size = UDim2.fromOffset(math.random(8, 14), math.random(14, 22))
		k.BackgroundColor3 = farben[math.random(#farben)]
		k.BorderSizePixel = 0
		k.Rotation = math.random(0, 360)
		k.Parent = container
		local winkel = math.random() * math.pi * 2
		local weite = 0.15 + math.random() * 0.3
		local ziel = UDim2.fromScale(0.5 + math.cos(winkel) * weite, 0.35 + math.sin(winkel) * weite * 1.2)
		tween(k, 0.6, { Position = ziel, Rotation = k.Rotation + math.random(-180, 180) }, Enum.EasingStyle.Quint)
		task.delay(0.6, function()
			if k.Parent then
				tween(k, 1.4, {
					Position = ziel + UDim2.fromScale(0, 0.4),
					Rotation = k.Rotation + math.random(-360, 360),
					BackgroundTransparency = 1,
				}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end
		end)
		Debris:AddItem(k, 2.2)
	end
end

local function textPuls(label, staerke)
	local skala = label:FindFirstChildOfClass("UIScale")
	skala.Scale = staerke
	tween(skala, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
end

------------------------------------------------------------------ DIE ANIMATION

-- eintraege = Liste von { petName, seltenheit, eiName, modellName, eiFarbe, petFarbe } (1 bis 3 Eier).
-- Mehrere Eier stehen nebeneinander, werden zusammen angetippt und brechen gleichzeitig auf.
local function spieleEiAnimation(eintraege)
	local anzahl = #eintraege
	if anzahl == 0 then
		return
	end
	local mehrere = anzahl > 1
	local function farbeVon(e)
		return e.petFarbe or PET_FARBEN[e.petName] or EINSTELLUNGEN.StrahlenFarbe
	end

	local ui = baueGui(mehrere)
	ui.gui.Parent = playerGui

	local verbindungen = {}
	local steuerung
	local promptsVorher

	-- Abstand und Größe in der 3D-Bühne (Kamera bei z = 12, FieldOfView 40)
	local ABSTAND = 6.2
	local zielGroesse = if mehrere then 4.2 else 5
	local function xVon(i)
		return (i - (anzahl + 1) / 2) * ABSTAND
	end
	-- x in der Welt → Position (Anteil) auf der Bühne, für die Namensschilder
	local halbeBreite = 12 * math.tan(math.rad(20)) * (if mehrere then MEHRERE_SEITENVERHAELTNIS else 1)
	local function bildschirmX(x)
		return 0.5 + x / (2 * halbeBreite)
	end

	local ok, fehler = pcall(function()
		if EINSTELLUNGEN.SpielerEinfrieren then
			pcall(function()
				local playerModule = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
				steuerung = playerModule:GetControls()
				steuerung:Disable()
			end)
		end
		pcall(function()
			promptsVorher = ProximityPromptService.Enabled
			ProximityPromptService.Enabled = false
		end)

		-- Klicks / Tipps zählen
		local tipps = 0
		table.insert(verbindungen, UserInputService.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch then
				tipps += 1
			end
		end))
		local function warteAufTipp(maxZeit)
			local vorher = tipps
			local ende = os.clock() + maxZeit
			while tipps == vorher and os.clock() < ende do
				RunService.RenderStepped:Wait()
			end
		end

		-- Eier nebeneinander
		local eier = {}
		for i, e in ipairs(eintraege) do
			local ei = holeModell("Eier", e.eiName) or standardEi(e.eiFarbe)
			local skala = vorbereiten(ei, zielGroesse)
			ei:ScaleTo(skala * 0.01)
			ei.Parent = ui.vp
			eier[i] = { Model = ei, Skala = skala, X = xVon(i) }
		end

		-- Strahlen drehen
		local strahlWinkel, strahlTempo = 0, 25
		table.insert(verbindungen, RunService.RenderStepped:Connect(function(dt)
			strahlWinkel += dt * strahlTempo
			for i, balken in ipairs(ui.strahlBalken) do
				balken.Rotation = strahlWinkel + (i - 1) * 15
			end
		end))

		-- 1) EIER FLIEGEN GROSS VOR DIE KAMERA
		if EINSTELLUNGEN.Abdunkeln > 0 then
			tween(ui.hintergrund, 0.3, { BackgroundTransparency = 1 - EINSTELLUNGEN.Abdunkeln })
		end
		tween(ui.strahlen, 0.4, { GroupTransparency = 0.55 })
		animiere(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out, function(a)
			for _, ei in eier do
				ei.Model:ScaleTo(ei.Skala * math.max(a, 0.01))
				ei.Model:PivotTo(CFrame.new(ei.X, (1 - a) * -4, 0) * CFrame.Angles(0, (1 - a) * 2, 0))
			end
		end)
		tween(ui.tippText, 0.25, { TextTransparency = 0 })
		tween(ui.tippText.UIStroke, 0.25, { Transparency = 0 })

		-- Ei-Steuerung pro Frame: leichtes Schweben + Hüpfer nach jedem Tipp (jedes Ei etwas versetzt)
		local unten = CFrame.new(0, -2.5 * zielGroesse / 5, 0)
		local groesse, stoss, stossRichtung, zeit = 1, 0, 1, 0
		local eiTreiber = RunService.RenderStepped:Connect(function(dt)
			zeit += dt
			stoss -= stoss * math.min(1, dt * 7)
			for i, ei in eier do
				local phase = (i - 1) * 0.8
				local richtung = if i % 2 == 0 then -stossRichtung else stossRichtung
				local kippen = math.sin(zeit * 38 + phase) * 0.35 * stoss * richtung
				ei.Model:ScaleTo(ei.Skala * groesse * (1 + 0.2 * stoss))
				ei.Model:PivotTo(CFrame.new(ei.X, math.sin(zeit * 2.2 + phase) * 0.15 + stoss * 0.4, 0) * unten * CFrame.Angles(0, 0, kippen) * unten:Inverse())
			end
		end)
		table.insert(verbindungen, eiTreiber)

		-- 2) TIPPEN
		local gelb = Color3.fromRGB(255, 225, 50)
		for nr = 1, EINSTELLUNGEN.KlicksZumOeffnen do
			warteAufTipp(EINSTELLUNGEN.AutoTippNach)
			local anteil = nr / EINSTELLUNGEN.KlicksZumOeffnen
			spieleSound(EINSTELLUNGEN.Sounds.Tipp, 0.6, 0.9 + nr * 0.12)
			stoss = 1
			stossRichtung = (nr % 2 == 0) and -1 or 1
			groesse *= 0.93
			strahlTempo = 25 + nr * 30
			ui.strahlen.GroupTransparency = 0
			ui.strahlen.Size = UDim2.fromScale(1.7, 1.7)
			tween(ui.strahlen, 0.45, { GroupTransparency = 0.55 - 0.3 * anteil, Size = UDim2.fromScale(1.4, 1.4) })
			ui.tippText.TextColor3 = WEISS:Lerp(gelb, anteil)
			textPuls(ui.tippText, 1.35)
			task.wait(0.15)
		end
		task.wait(0.2)

		-- 3) EIER ZIEHEN SICH ZU STERNEN ZUSAMMEN
		eiTreiber:Disconnect()
		spieleSound(EINSTELLUNGEN.Sounds.Aufplatzen, 0.8)
		tween(ui.tippText, 0.2, { TextTransparency = 1 })
		tween(ui.tippText.UIStroke, 0.2, { Transparency = 1 })
		strahlTempo = 260
		tween(ui.strahlen, 0.45, { Size = UDim2.fromScale(0.5, 0.5), GroupTransparency = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		animiere(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.In, function(a)
			local z = 0.15 * (1 - a)
			for _, ei in eier do
				ei.Model:ScaleTo(ei.Skala * groesse * math.max(1 - a, 0.01))
				ei.Model:PivotTo(CFrame.new(ei.X + (math.random() - 0.5) * z, (math.random() - 0.5) * z, 0) * CFrame.Angles(0, a * 6, 0))
			end
		end)
		for _, ei in eier do
			ei.Model:Destroy()
		end

		-- Blitz
		ui.blitz.BackgroundTransparency = 0.1
		tween(ui.blitz, 0.5, { BackgroundTransparency = 1 })

		-- 4) PETS ERSCHEINEN (nebeneinander)
		local pets = {}
		for i, e in ipairs(eintraege) do
			-- Pet-Modelle aus ReplicatedStorage.PetModels schauen nach -Z: um 180° drehen, damit sie zur Kamera schauen
			local dreh = CFrame.new()
			local pet = holeModell("PetModels", e.modellName)
			if pet then
				dreh = CFrame.Angles(0, math.pi, 0)
			else
				pet = holeModell("Pets", e.petName)
			end
			if not pet then
				local bauer = PET_BAUER[e.petName] or baueKatze
				pet = bauer()
			end
			local skala = vorbereiten(pet, zielGroesse)
			pet:ScaleTo(skala * 0.01)
			pet.Parent = ui.vp
			pets[i] = { Model = pet, Skala = skala, X = xVon(i), Dreh = dreh }
		end

		strahlTempo = 35
		ui.strahlen.GroupColor3 = EINSTELLUNGEN.StrahlenFarbe:Lerp(farbeVon(eintraege[1]), 0.5)
		tween(ui.strahlen, 0.5, { Size = UDim2.fromScale(1.5, 1.5), GroupTransparency = 0.2 }, Enum.EasingStyle.Back)
		for _, e in ipairs(eintraege) do
			konfettiRegen(ui.konfetti, farbeVon(e))
		end
		spieleSound(EINSTELLUNGEN.Sounds.Erscheinen, 0.7)

		-- Namen: ein Ei → großer Text unten; mehrere → je ein Schild unter jedem Pet
		local schilder = {}
		if mehrere then
			for i, e in ipairs(eintraege) do
				local x = bildschirmX(xVon(i))
				local name = beschriftung(ui.buehne, "PetName" .. i, 0.8, 0.1, 0.3)
				name.Position = UDim2.fromScale(x, 0.8)
				name.Text = (e.petName or "???") .. "!"
				local unter = beschriftung(ui.buehne, "Untertitel" .. i, 0.9, 0.065, 0.3)
				unter.Position = UDim2.fromScale(x, 0.9)
				unter.Text = e.seltenheit or "Neues Pet!"
				unter.TextColor3 = farbeVon(e)
				for nr, label in { name, unter } do
					local skala = label:FindFirstChildOfClass("UIScale")
					skala.Scale = 0
					task.delay((i - 1) * 0.12 + (nr - 1) * 0.08, function()
						tween(skala, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
					end)
					table.insert(schilder, skala)
				end
			end
		else
			local e = eintraege[1]
			ui.name.Text = (e.petName or "???") .. "!"
			ui.untertitel.Text = e.seltenheit or "Neues Pet!"
			ui.untertitel.TextColor3 = farbeVon(e)
			tween(ui.name, 0.5, { Position = UDim2.fromScale(0.5, 0.8) }, Enum.EasingStyle.Back)
			task.delay(0.1, function()
				tween(ui.untertitel, 0.5, { Position = UDim2.fromScale(0.5, 0.89) }, Enum.EasingStyle.Back)
			end)
		end

		animiere(0.7, Enum.EasingStyle.Back, Enum.EasingDirection.Out, function(a)
			for _, pet in pets do
				pet.Model:ScaleTo(pet.Skala * math.max(a, 0.01))
				pet.Model:PivotTo(CFrame.new(pet.X, (1 - a) * -1.5, 0) * CFrame.Angles(0, (1 - a) * math.pi * 2, 0) * pet.Dreh)
			end
		end)

		local idleStart = os.clock()
		local idle = RunService.RenderStepped:Connect(function()
			local t = os.clock() - idleStart
			for i, pet in pets do
				local phase = (i - 1) * 0.9
				local huepfer = math.abs(math.sin(t * 3 + phase)) * 0.35
				pet.Model:PivotTo(CFrame.new(pet.X, huepfer, 0) * CFrame.Angles(0, math.sin(t * 1.3 + phase) * 0.45, 0) * pet.Dreh)
			end
		end)
		table.insert(verbindungen, idle)

		-- 5) WARTEN (oder Klick), dann AUSBLENDEN (bei mehreren etwas länger)
		task.wait(0.5)
		warteAufTipp(EINSTELLUNGEN.AnzeigeDauer + (anzahl - 1) * 0.75)

		tween(ui.name, 0.3, { Position = UDim2.fromScale(0.5, 1.2) }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		tween(ui.untertitel, 0.3, { Position = UDim2.fromScale(0.5, 1.3) }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		for _, skala in schilder do
			tween(skala, 0.25, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		end
		tween(ui.strahlen, 0.35, { GroupTransparency = 1 })
		tween(ui.hintergrund, 0.4, { BackgroundTransparency = 1 })
		idle:Disconnect()
		animiere(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In, function(a)
			for _, pet in pets do
				pet.Model:ScaleTo(pet.Skala * math.max(1 - a, 0.01))
			end
		end)
		task.wait(0.1)
	end)

	for _, v in ipairs(verbindungen) do
		v:Disconnect()
	end
	ui.gui:Destroy()
	if steuerung then
		steuerung:Enable()
	end
	if promptsVorher ~= nil then
		pcall(function()
			ProximityPromptService.Enabled = promptsVorher
		end)
	end
	if not ok then
		warn("[EiAnimation] Fehler:", fehler)
	end
end

------------------------------------------------------------------ START

local warteschlange = {}
local laeuft = false

local GRUPPEN_FENSTER = 0.35 -- Eier, die so kurz nacheinander kommen (z. B. "Kaufen 3"), schlüpfen zusammen
local MAX_NEBENEINANDER = 3

-- eintrag = { petName, seltenheit, eiName, modellName, eiFarbe, petFarbe }
local function eiOeffnen(eintrag)
	table.insert(warteschlange, eintrag)
	if laeuft then
		return
	end
	laeuft = true
	task.wait(GRUPPEN_FENSTER)
	while #warteschlange > 0 do
		local gruppe = {}
		while #warteschlange > 0 and #gruppe < MAX_NEBENEINANDER do
			table.insert(gruppe, table.remove(warteschlange, 1))
		end
		spieleEiAnimation(gruppe)
	end
	laeuft = false
end

-- Anschluss an den HöhlenMiner: der PetService schickt Remotes.EggHatched(eggName, petName)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PetConfig = require(Shared:WaitForChild("PetConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local DEUTSCHE_NAMEN = { Cat = "Katze", Dog = "Hund", Frog = "Frosch", Bunny = "Hase", Cow = "Kuh", Ostrich = "Strauß" }
local SELTENHEIT = { Common = "Gewöhnlich", Uncommon = "Ungewöhnlich", Rare = "Selten", Epic = "Episch", Legendary = "Legendär" }

Remotes.EggHatched.OnClientEvent:Connect(function(eggName, petName)
	local pet = PetConfig.Pets[petName]
	local egg = PetConfig.Eggs[eggName]
	local anzeigeName = DEUTSCHE_NAMEN[petName] or (pet and pet.DisplayName) or petName
	local seltenheit = pet and string.format("%s · x%.1f Raffinerie-Bonus", SELTENHEIT[pet.Rarity] or pet.Rarity, pet.Multiplier) or nil
	local petFarbe = pet and PetConfig.RarityColors and PetConfig.RarityColors[pet.Rarity] or nil
	task.spawn(eiOeffnen, { petName = anzeigeName, seltenheit = seltenheit, eiName = eggName, modellName = petName, eiFarbe = egg and egg.Color, petFarbe = petFarbe })
end)

-- Kompatibel zur Original-Datei: falls es ein RemoteEvent "EiOeffnen" gibt, funktioniert es auch
local remote = ReplicatedStorage:FindFirstChild("EiOeffnen")
if remote and remote:IsA("RemoteEvent") then
	remote.OnClientEvent:Connect(function(petName, seltenheit, eiName)
		task.spawn(eiOeffnen, { petName = petName, seltenheit = seltenheit, eiName = eiName })
	end)
end

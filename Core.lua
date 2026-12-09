----------------------------------------------
-- Create the addon object
----------------------------------------------
ArcHUD = LibStub("AceAddon-3.0"):NewAddon("ArcHUD",
	"AceConsole-3.0",
	"AceEvent-3.0",
	"AceHook-3.0",
	"AceTimer-3.0")

-- Version
ArcHUD.version = "@project-version@ (@project-abbreviated-hash@)"
ArcHUD.codename = "Pandemic"
ArcHUD.authors = "nyyr, Nenie"

-- Classic specifics
ArcHUD.isClassicWoW = (WOW_PROJECT_ID == WOW_PROJECT_CLASSIC)
ArcHUD.isClassicTbc = (WOW_PROJECT_ID == WOW_PROJECT_BURNING_CRUSADE_CLASSIC)
ArcHUD.isClassicWrath = (WOW_PROJECT_ID == WOW_PROJECT_WRATH_CLASSIC)
ArcHUD.isClassicCata = (WOW_PROJECT_ID == WOW_PROJECT_CATACLYSM_CLASSIC)
ArcHUD.isClassicMop = (WOW_PROJECT_ID == WOW_PROJECT_MISTS_CLASSIC)
-- WoW Forever: retail API, vanilla content. WOW_PROJECT_CAMELOT only exists on that client.
ArcHUD.isForever = (WOW_PROJECT_CAMELOT ~= nil and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT)
-- generic classic only up to Wrath
ArcHUD.classic = ArcHUD.isClassicWoW or ArcHUD.isClassicTbc or ArcHUD.isClassicWrath
-- generic feature switches based on expansion
ArcHUD.hasHealPrediction = not ArcHUD.classic
ArcHUD.hasAbsorbs = not ArcHUD.classic and not ArcHUD.isClassicCata
ArcHUD.hasPetHappiness = ArcHUD.classic or ArcHUD.isForever

-- Detect 12.0.0+ (Midnight) - check for secret value API
ArcHUD.isMidnight = (issecretvalue ~= nil) or (UnitHealthPercent ~= nil) or (C_CurveUtil ~= nil)
ArcHUD.UnitCastingInfo = UnitCastingInfo
ArcHUD.UnitChannelInfo = UnitChannelInfo

if ArcHUD.isClassicWoW then
	ArcHUD.LibClassicCasterino = LibStub("LibClassicCasterino", true)
	ArcHUD.UnitCastingInfo = function(unit)
        return ArcHUD.LibClassicCasterino:UnitCastingInfo(unit)
    end
    ArcHUD.UnitChannelInfo = function(unit)
        return ArcHUD.LibClassicCasterino:UnitChannelInfo(unit)
    end
end

-- Locale object
local L = LibStub("AceLocale-3.0"):GetLocale("ArcHUD_Core")

-- Debugging levels
--   1 Warning
--   2 Info
--   3 Notice
--   4 Off
local debugLevels = {"warn", "info", "notice", "off"}
local d_warn = 1
local d_info = 2
local d_notice = 3

-- Set up tables
ArcHUD.movableFrames = {}
ArcHUD.Nameplates = {}
ArcHUD.timers = {}

-- Set up default configuration
ArcHUD.defaults = {
	profile = {
		Debug = nil,
		TargetFrame = true,
		PlayerFrame = false,
		PlayerModel = true,
		MobModel = true,
		ShowGuild = true,
		ShowClass = false,
		Width = 30,
		YLoc = 0,
		XLoc = 0,
		FadeFull = 0.1,
		FadeOOC = 0.5,
		FadeIC = 0.75,
		RingVisibility = 3,
		PartyLock = true,
		TargetTarget = true,
		TargetTargetTarget = true,
		Nameplate_player = true,
		Nameplate_pet = true,
		Nameplate_target = false,
		Nameplate_targettarget = false,
		Nameplate_targettargettarget = false,
		NameplateCombat = false,
		HoverMsg = false,
		HoverDelay = 1.5,
		Scale = 1.0,
		ScaleTargetFrame = 1.0,
		AttachTop = false,
		ShowBuffs = true,
		ShowOnlyBuffsCastByPlayer = false,
		ReverseBuffCooldowns = false,
		ShowBuffTooltips = true,
		HideBuffTooltipsIC = false,
		HideBuffTimerText = false,
		BuffIconSize = 20,
		ShowHealthPowerTextMax = true,
		BlizzPlayer = true,
		BlizzTarget = true,
		BlizzFocus = true,
		BlizzSpellActCenter = true,
		BlizzSpellActScale = 0.8,
		BlizzSpellActOpacity = 1.0,
		ShowPVP = true,
		-- deprecated: ShowComboPoints = true,
		Positions = {},
		ShowResting = true,
		-- deprecated: ShowHolyPowerPoints = false,
		-- deprecated: ShowSoulShardPoints = false,
		-- deprecated: ShowChiPoints = false,
		-- deprecated: ShowRunePoints = false,
		-- deprecated: ShowSoulFragmentPoints = false,
		-- deprecated: ColorComboPoints = {r = 1, g = 1, b = 0},
		-- deprecated: ColorOldComboPoints = {r = 0.5, g = 0.5, b = 0.5},
		-- deprecated: OldComboPointsDecay = 10.0,
		CustomModules = {},
	}
}

-- Setup class colors
ArcHUD.ClassColor = {
	["MAGE"] =		"69CCF0",
	["WARLOCK"] =	"9482C9",
	["PRIEST"] =	"FFFFFF",
	["DRUID"] =		"FF7D0A",
	["SHAMAN"] =	"0070DE",
	["PALADIN"] =	"F58CBA",
	["ROGUE"] =		"FFF569",
	["HUNTER"] =	"ABD473",
	["WARRIOR"] =	"C79C6E",
	["DEATHKNIGHT"] = "C41F3B",
	["MONK"] = 		"00FF96"
}

-- Reputation colors
ArcHUD.RepColor = { "FF4444", "DD4444", "DD7744", "BB9944", "44DD44", "55EE44", "66FF44"}

-- for backward compatibility (WoW 4.x-5.x)
if not UnitIsGroupLeader then
	UnitIsGroupLeader = UnitIsPartyLeader
end

----------------------------------------------
-- Print debug message
----------------------------------------------
function ArcHUD:LevelDebug(level, msg, ...)
	if (self.db.global.debugLevel) then
		if (level <= self.db.global.debugLevel) then
			self:Printf(msg, ...)
		end
	end
end

----------------------------------------------
-- Return current debug level
----------------------------------------------
function ArcHUD:GetDebugLevel()
	return self.db.global.debugLevel
end

----------------------------------------------
-- Set debug level
----------------------------------------------
function ArcHUD:SetDebugLevel(level)
	if (level == nil) or (level > 0 and level <= 4) then
		local levelName = "off"
		if (level ~= nil) then
			levelName = debugLevels[level]
			self:Printf(L["CMD_OPTS_DEBUG_SET"], levelName)
		end
		self.db.global.debugLevel = level
	else
		self:Print("Invalid debug level: "..level)
	end
end

----------------------------------------------
-- OnInitialize()
----------------------------------------------
function ArcHUD:OnInitialize()
	-- Set up database
	self.db = LibStub("AceDB-3.0"):New("ArcHUD3DB", ArcHUD.defaults, "profile")

	-- Set debug level
	--self:SetDebugging(true)
	self:SetDebugLevel(self.db.profile.Debug)

	self:LevelDebug(d_info, "Registering timers")
	self:RegisterTimer("UpdatePetNamePlate", self.UpdatePetNamePlate, 2, self, true)
	self:RegisterTimer("UpdateTargetTarget", self.UpdateTargetTarget, 1, self, true)
	self:RegisterTimer("CheckNamePlateMouseOver", self.CheckNamePlateMouseOver, 0.1, self, true)
	self:RegisterTimer("UpdateTargetPower", self.UpdateTargetPower, 0.1, self, true)

	self:LevelDebug(d_info, "Creating HUD frame elements")
	self.TargetHUD = self:CreateHUDFrames()

	self:InitConfig()
	
	self:SendMessage("ARCHUD_LOADED")
	
	self.db.RegisterCallback(self, "OnProfileChanged", "OnProfileChanged")
	
	self:LevelDebug(d_notice, "ArcHUD has been initialized.")
end

----------------------------------------------
-- OnEnable()
----------------------------------------------
function ArcHUD:OnEnable()
	self:LevelDebug(d_notice, "Registering events")
	
	-- basic events
	self:RegisterEvent("PLAYER_ENTERING_WORLD",	"EventHandler")

	self:RegisterEvent("PLAYER_ENTER_COMBAT",	"CombatStatus")
	self:RegisterEvent("PLAYER_LEAVE_COMBAT", 	"CombatStatus")
	self:RegisterEvent("PLAYER_REGEN_ENABLED", 	"CombatStatus")
	self:RegisterEvent("PLAYER_REGEN_DISABLED",	"CombatStatus")
	self:RegisterEvent("PET_ATTACK_START",		"CombatStatus")
	self:RegisterEvent("PET_ATTACK_STOP",		"CombatStatus")

	self:RegisterEvent("UNIT_FACTION",			"UpdateFaction")
	self:RegisterEvent("GROUP_ROSTER_UPDATE",	"UpdateFaction")

	self:RegisterEvent("RAID_TARGET_UPDATE",	"UpdateRaidTargetIcon")

	self:RegisterEvent("PLAYER_FLAGS_CHANGED")
	self:RegisterEvent("PLAYER_UPDATE_RESTING")

	if ArcHUD.hasPetHappiness then
		self:RegisterEvent("UNIT_HAPPINESS", "UpdatePetNamePlate")
	end

	self:RegisterMessage("ARCHUD_FRAME_MOVED", 	"CheckFrames")

	-- Set initial combat flags
	self.PlayerIsInCombat = false
	self.PlayerIsRegenOn = true
	self.PetIsInCombat = false

	self:LevelDebug(d_warn, "OnProfileChanged() A")
	self:OnProfileChanged()
	self:LevelDebug(d_warn, "OnProfileChanged() B")

	self.Enabled = true
	
	ArcHUDFrame:Show()
	
	self:LevelDebug(d_notice, "Triggering ring enable event")
	self:SendMessage("ARCHUD_MODULE_ENABLE")
	self:LevelDebug(d_info, L["TEXT_ENABLED"])
	
	if (AH_RuneFrame) then
		AH_RuneFrame:Show()
	end
	
	-- load custom buff modules (OnInitialize() is too early)
	self:LoadCustomBuffModules()
end

----------------------------------------------
-- OnDisable()
----------------------------------------------
function ArcHUD:OnDisable()
	self:LevelDebug(d_notice, "Triggering ring disable event")
	self:SendMessage("ARCHUD_MODULE_DISABLE")

	self:HideBlizzardPlayer(true)
	self:HideBlizzardTarget(true)
	self:HideBlizzardFocus(true)
	
	-- basic events
	self:UnregisterEvent("PLAYER_ENTERING_WORLD")

	self:UnregisterEvent("PLAYER_ENTER_COMBAT")
	self:UnregisterEvent("PLAYER_LEAVE_COMBAT")
	self:UnregisterEvent("PLAYER_REGEN_ENABLED")
	self:UnregisterEvent("PLAYER_REGEN_DISABLED")
	self:UnregisterEvent("PET_ATTACK_START")
	self:UnregisterEvent("PET_ATTACK_STOP")

	self:UnregisterEvent("UNIT_FACTION")
	self:UnregisterEvent("PARTY_MEMBERS_CHANGED")

	self:UnregisterEvent("RAID_TARGET_UPDATE")

	self:UnregisterEvent("PLAYER_FLAGS_CHANGED")
	self:UnregisterEvent("PLAYER_UPDATE_RESTING")

	if ArcHUD.hasPetHappiness then
		self:UnregisterEvent("UNIT_HAPPINESS")
	end

	self:UnregisterMessage("ARCHUD_FRAME_MOVED")
	
	-- Hide frame
	ArcHUDFrame:Hide()

	self.Enabled = false
	self:LevelDebug(d_info, L["TEXT_DISABLED"])
end

----------------------------------------------
-- OnProfileChanged()
----------------------------------------------
function ArcHUD:OnProfileChanged(db, profile)
	self.updating = true

	self:UnregisterAll()
	self:LevelDebug(d_notice, "OnProfileChanged()")
	
	if(self.db.profile.BlizzPlayer and self.BlizzPlayerHidden or not self.db.profile.BlizzPlayer and not self.BlizzPlayerHidden) then
		self:HideBlizzardPlayer(self.db.profile.BlizzPlayer)
	end
	if(self.db.profile.BlizzTarget and self.BlizzTargetHidden or not self.db.profile.BlizzTarget and not self.BlizzTargetHidden) then
		self:HideBlizzardTarget(self.db.profile.BlizzTarget)
	end
	if(self.db.profile.BlizzFocus and self.BlizzFocusHidden or not self.db.profile.BlizzFocus and not self.BlizzFocusHidden) then
		self:HideBlizzardFocus(self.db.profile.BlizzFocus)
	end
	
	if (SpellActivationOverlayFrame) then
		SpellActivationOverlayFrame:SetScale(self.db.profile.BlizzSpellActScale)
		if self.db.profile.BlizzSpellActCenter then
			SpellActivationOverlayFrame:ClearAllPoints()
			SpellActivationOverlayFrame:SetPoint("CENTER", ArcHUDFrame, "CENTER", 0, -87)
		else
			SpellActivationOverlayFrame:ClearAllPoints()
			SpellActivationOverlayFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
		end
		self:HookBlizzardSpellActivation((self.db.profile.BlizzSpellActOpacity < 1.0))
	end
	
	if (self.db.profile.PlayerFrame) then
		self:SetNameplateVisible(self.Nameplates.player, true)
		self:SetNameplateVisible(self.Nameplates.pet, true)
	else
		self:SetNameplateVisible(self.Nameplates.player, false)
		self:SetNameplateVisible(self.Nameplates.pet, false)
	end
	
	if(self.db.profile.TargetFrame) then
		self:LevelDebug(d_notice, "Targetframe enabled. Registering unit events")
		self:RegisterEvent("UNIT_HEALTH", 			"EventHandler")
		self:RegisterEvent("UNIT_MAXHEALTH", 		"EventHandler")
		self:RegisterEvent("UNIT_POWER_UPDATE", 	"EventHandler")
		self:RegisterEvent("UNIT_MAXPOWER",			"EventHandler")
		self:RegisterEvent("UNIT_DISPLAYPOWER", 	"EventHandler")
		if(self.db.profile.ShowBuffs) then
			self:RegisterEvent("UNIT_AURA", 		"TargetAuras")
		else
			for i=1,40 do
				self.TargetHUD["Buff"..i]:Hide()
				self.TargetHUD["Debuff"..i]:Hide()
			end
		end
		self:RegisterEvent("PLAYER_TARGET_CHANGED",	  "TargetUpdate")
		if (not ArcHUD.classic) then
			self:RegisterEvent("PLAYER_FOCUS_CHANGED", 	  "TargetUpdate")
		end

		-- Show target frame if we have a target
		if(UnitExists("target")) then
			self:TargetUpdate()
		end

		self:LevelDebug(d_notice, "Enabling TargetTarget updates")
		-- Enable Target's Target('s Target) updates
		self:StartTimer("UpdateTargetTarget")

		if(self.db.profile.AttachTop) then
			self:LevelDebug(d_notice, "Attaching targetframe to top")
			self.TargetHUD:ClearAllPoints()
			self.TargetHUD:SetPoint("BOTTOM", self.TargetHUD:GetParent(), "TOP", 0, -100)
		else
			self:LevelDebug(d_notice, "Attaching targetframe to bottom")
			self.TargetHUD:ClearAllPoints()
			self.TargetHUD:SetPoint("TOP", self.TargetHUD:GetParent(), "BOTTOM", 0, -60)
		end

		-- Check for custom frame placements
		for id, pos in pairs(self.db.profile.Positions) do
			if(type(pos) == "table") then
				self.movableFrames[id]:ClearAllPoints()
				self.movableFrames[id]:SetPoint("BOTTOMLEFT", WorldFrame, "BOTTOMLEFT", pos.x, pos.y)
			end
		end
	else
		self:StopTimer("UpdateTargetTarget")
		self:StopTimer("UpdateTargetPower")
		self.TargetHUD:SetAlpha(0)
		self.TargetHUD:Lock()
		
		self:UnregisterEvent("UNIT_HEALTH", 			"EventHandler")
		self:UnregisterEvent("UNIT_MAXHEALTH", 			"EventHandler")
		self:UnregisterEvent("UNIT_POWER_UPDATE", 				"EventHandler")
		self:UnregisterEvent("UNIT_MAXPOWER",			"EventHandler")
		self:UnregisterEvent("UNIT_DISPLAYPOWER", 		"EventHandler")
		self:UnregisterEvent("UNIT_AURA", 				"TargetAuras")
		self:UnregisterEvent("PLAYER_TARGET_CHANGED",	"TargetUpdate")
		if (not ArcHUD.classic) then
			self:UnregisterEvent("PLAYER_FOCUS_CHANGED", 	"TargetUpdate")
		end
	end

	self:LevelDebug(d_notice, "Positioning ring anchors. Width: "..self.db.profile.Width)
	-- Position the HUD according to user settings
	anchorModule = self:GetModule("Anchors", true)
	if not (anchorModule == nil) then
		self:GetModule("Anchors").Left:ClearAllPoints()
		self:GetModule("Anchors").Left:SetPoint("TOPLEFT", ArcHUDFrame, "TOPLEFT", 0-self.db.profile.Width, 0)
		self:GetModule("Anchors").Right:ClearAllPoints()
		self:GetModule("Anchors").Right:SetPoint("TOPLEFT", ArcHUDFrame, "TOPRIGHT", self.db.profile.Width, 0)
	end

	--self:LevelDebug(d_notice, "Position frame. YLoc: "..self.db.profile.YLoc.." XLoc: "..self.db.profile.XLoc)
	ArcHUDFrame:ClearAllPoints()
	ArcHUDFrame:SetPoint("CENTER", WorldFrame, "CENTER", self.db.profile.XLoc, self.db.profile.YLoc)

	--self:LevelDebug(d_notice, "Setting scale. Scale: "..self.db.profile.Scale)
	-- Scale the HUD according to user settings.
	ArcHUDFrame:SetScale(self.db.profile.Scale)
	
	-- Scale TargetHUD according to user settings (relative to ArcHUDFrame).
	self.TargetHUD:SetScale(self.db.profile.ScaleTargetFrame)
	
	-- Set playername
	self:UpdateFaction()
	self:PLAYER_UPDATE_RESTING()

	-- Enable nameplate updates
	self:RestartNamePlateTimers()
	
	-- Update target HUD
	self:UpdateTargetHUD()
	-- Apply ToT/ToTToT visibility and interactivity immediately when options change
	if self.db.profile.TargetFrame then
		self:UpdateTargetTarget()
	end
	
	-- Modules
	self:SendMessage("ARCHUD_MODULE_UPDATE")
	
	self.updating = false

	self:LevelDebug(d_notice, "OnProfileChanged() done")
end

----------------------------------------------
-- UnregisterAll()
----------------------------------------------
function ArcHUD:UnregisterAll()
	self:LevelDebug(d_notice, "Unregistering events")

	self:UnregisterEvent("UNIT_HEALTH")
	self:UnregisterEvent("UNIT_MAXHEALTH")
	self:UnregisterEvent("UNIT_POWER_UPDATE")
	self:UnregisterEvent("UNIT_MAXPOWER")
	self:UnregisterEvent("UNIT_DISPLAYPOWER")

	self:UnregisterEvent("UNIT_AURA")
	self:UnregisterEvent("UNIT_FACTION") 
	self:UnregisterEvent("PLAYER_TARGET_CHANGED") 
	if (not ArcHUD.classic) then
		self:UnregisterEvent("PLAYER_FOCUS_CHANGED") 
	end

	self:LevelDebug(d_notice, "Disabling timers")
	self:StopTimer("UpdateTargetTarget")
	self:StopTimer("UpdatePetNamePlate")
	self:StopTimer("CheckNamePlateMouseOver")
	self:StopTimer("UpdateTargetPower")

	self:LevelDebug(d_notice, "Hiding frames")
	for i=1,40 do
		self.TargetHUD["Buff"..i]:Hide()
		self.TargetHUD["Debuff"..i]:Hide()
	end
	self.TargetHUD:SetAlpha(0)
end

----------------------------------------------
-- ResetOptionsConfirm()
----------------------------------------------
function ArcHUD:ResetOptionsConfirm()
	self.db:ResetDB()
	self:OnProfileChanged()
	self:Print(L["TEXT_RESET_CONFIRM"])
end

----------------------------------------------
-- Completely refresh HUD
----------------------------------------------
function ArcHUD:UpdateTargetHUD()
	self:TargetUpdate()
end

----------------------------------------------
-- TargetUpdate()
----------------------------------------------
function ArcHUD:TargetUpdate(event, arg1)
	
	-- Make sure we are targeting someone and that ArcHUD is enabled
	if (UnitExists("target") and self.db.profile.TargetFrame) then
		--self:LevelDebug(d_info, "TargetUpdate: Updating target frame...")

		-- 3D target model
		if((self.db.profile.PlayerModel and UnitIsPlayer("target")) or (self.db.profile.MobModel and not UnitIsPlayer("target"))) then
			local modelWasShown = self.TargetHUD.Model:IsShown()
			self.TargetHUD.Model:Show()
			-- Model:SetUnit restarts the model's animations and spell effects, and
			-- TargetUpdate is re-run every second by the UpdateTargetTarget path as a
			-- safety net - so calling it unconditionally reset the model ~1/sec. Only
			-- re-set the unit when the target actually changed, or when the model has
			-- just been revealed (settings toggle, target type change).
			if (event == "PLAYER_TARGET_CHANGED") or (not modelWasShown) then
				self.TargetHUD.Model:SetUnit("target")
			end
			--self:LevelDebug(d_notice, "TargetUpdate: Enabling 3D model. Player - "..((self.db.profile.PlayerModel and UnitIsPlayer("target")) and "yes" or "no")..", Mob - "..((self.db.profile.MobModel and not UnitIsPlayer("target")) and "yes" or "no"))
		else
			self.TargetHUD.Model:Hide()
			--self:LevelDebug(d_notice, "TargetUpdate: Disabling 3D model")
		end

		self.TargetHUD:SetAlpha(1)

		if(UnitIsDead("target") or UnitIsGhost("target")) then
			self.TargetHUD.HPText:SetText("Dead")
		else
			if ArcHUD.isMidnight then
				-- 12.0.0+ (Midnight): Protect secret values
				local health, maxHealth = UnitHealth("target"), UnitHealthMax("target")
				local healthSecret = self:IsSecretValue(health)
				local maxHealthSecret = self:IsSecretValue(maxHealth)
				if not healthSecret and not maxHealthSecret then
					if self.db.profile.ShowHealthPowerTextMax then
						self.TargetHUD.HPText:SetText(self:fint(health).."/"..self:fint(maxHealth))
					else
						self.TargetHUD.HPText:SetText(self:fint(health))
					end
				else
					-- Values are secret - show percentage only
					local p = self:GetHealthPercent("target")
					local pctInt = math.floor(p * 100)
					self.TargetHUD.HPText:SetText(pctInt.."%")
				end
			else
				-- Pre-12.0.0: Use original system
				if self.db.profile.ShowHealthPowerTextMax then
					self.TargetHUD.HPText:SetText(self:fint(UnitHealth("target")).."/"..self:fint(UnitHealthMax("target")))
				else
					self.TargetHUD.HPText:SetText(self:fint(UnitHealth("target")))
				end
			end
		end

		-- Does the unit have power? If so we want to show it
		if ArcHUD.isMidnight then
			-- 12.0.0+ (Midnight): Protect secret values
			local maxPower = UnitPowerMax("target")
			local maxPowerSecret = self:IsSecretValue(maxPower)
			if not maxPowerSecret and maxPower > 0 then
				local power = UnitPower("target")
				local powerSecret = self:IsSecretValue(power)
				if not powerSecret then
					if self.db.profile.ShowHealthPowerTextMax then
						self.TargetHUD.MPText:SetText(self:fint(power).."/"..self:fint(maxPower))
					else
						self.TargetHUD.MPText:SetText(self:fint(power))
					end
				else
					local p = self:GetPowerPercent("target")
					local pctInt = math.floor(p * 100)
					self.TargetHUD.MPText:SetText(pctInt.."%")
				end
				self:StartTimer("UpdateTargetPower")
			else
				-- Try to show percentage if possible
				local p = self:GetPowerPercent("target")
				if p and not self:IsSecretValue(p) then
					local pctInt = math.floor(p * 100)
					if pctInt > 0 then
						self.TargetHUD.MPText:SetText(pctInt.."%")
						self:StartTimer("UpdateTargetPower")
					else
						self.TargetHUD.MPText:SetText(" ")
						self:StopTimer("UpdateTargetPower")
					end
				else
					self.TargetHUD.MPText:SetText(" ")
					self:StopTimer("UpdateTargetPower")
				end
			end
		else
			-- Pre-12.0.0: Use original system
			if (UnitPowerMax("target") > 0) then
				if self.db.profile.ShowHealthPowerTextMax then
					self.TargetHUD.MPText:SetText(self:fint(UnitPower("target")).."/"..self:fint(UnitPowerMax("target")))
				else
					self.TargetHUD.MPText:SetText(self:fint(UnitPower("target")))
				end
				self:StartTimer("UpdateTargetPower")
			else
				self.TargetHUD.MPText:SetText(" ")
				self:StopTimer("UpdateTargetPower")
			end
		end

		local addtolevel = ""
		if(self.db.profile.ShowClass) then
			-- these three are secret for restricted targets, and a secret can be
			-- neither concatenated nor used in an "or" chain
			local descriptor
			if(UnitIsPlayer("target")) then
				local className = UnitClass("target")
				if(not self:IsSecretValue(className)) then descriptor = className end
			else
				local family = UnitCreatureFamily("target")
				if(not self:IsSecretValue(family)) then
					descriptor = family
					if(not descriptor) then
						local creatureType = UnitCreatureType("target")
						if(not self:IsSecretValue(creatureType)) then descriptor = creatureType end
					end
				end
			end
			addtolevel = " " .. (descriptor or "Unknown")
			self.TargetHUD.Level:SetJustifyH("CENTER")
		else
			self.TargetHUD.Level:SetJustifyH("CENTER")
		end
		-- What kind of target is it? If UnitLevel returns negative we have a target whose
		--   level are too high to show or a boss
		if (UnitLevel("target") < 0) then
			if ( UnitClassification("target") == "worldboss" ) then
				self.TargetHUD.Level:SetText("Boss" .. addtolevel)
			else
				self.TargetHUD.Level:SetText("L??" .. addtolevel)
			end
		else
			if (UnitClassification("target") == "normal") then
				self.TargetHUD.Level:SetText("L" .. UnitLevel("target") .. addtolevel)
			-- Make sure we mark elites with a + after the level
			elseif (UnitClassification("target") == "elite") then
				self.TargetHUD.Level:SetText("L" .. UnitLevel("target") .. "+" .. addtolevel)
			-- Make sure we mark rares with Rare before level
			elseif (UnitClassification("target") == "rare") then
				self.TargetHUD.Level:SetText("Rare L" .. UnitLevel("target") .. addtolevel)
			-- Make sure we mark rareelites with Rare before level and a + after level
			elseif (UnitClassification("target") == "rareelite") then
				self.TargetHUD.Level:SetText("Rare L" .. UnitLevel("target") .. "+" .. addtolevel)
			end
		end

		-- Check if the target is friendly to the player
		targetfriend = UnitIsFriend("player","target")

		-- Color the level display based on the targets level in relation
		--  to player level
		if (targetfriend) then
			self.TargetHUD.Level:SetTextColor(1, 0.9, 0)
		elseif (UnitIsTrivial("target")) then
			self.TargetHUD.Level:SetTextColor(0.7, 0.7, 0.7)
		elseif (UnitLevel("target") == -1) then
			self.TargetHUD.Level:SetTextColor(1, 0, 0)
		elseif (UnitLevel("target") <= (UnitLevel("player")-3)) then
			self.TargetHUD.Level:SetTextColor(0, 0.9, 0)
		elseif (UnitLevel("target") >= (UnitLevel("player")+5)) then
			self.TargetHUD.Level:SetTextColor(1, 0, 0)
		elseif (UnitLevel("target") >= (UnitLevel("player")+3)) then
			self.TargetHUD.Level:SetTextColor(1, 0.5, 0)
		else
			self.TargetHUD.Level:SetTextColor(1, 0.9, 0)
		end

		-- Color the targets hp and mana text correctly
		local info = { r = 0.00, g = 1.00, b = 1.00 } -- alternate Mana color
		local powerType, powerToken, altR, altG, altB = UnitPowerType("target")
		if (powerType ~= nil and powerType > 0) then -- anything else then Mana
			info = PowerBarColor[powerType]
			if info == nil then
				if not (altR == nil or altG == nil or altB == nil) then
					info = { r = altR, g = altG, b = altB }
				end
			end
		elseif not (altR == nil or altG == nil or altB == nil) then
			info = { r = altR, g = altG, b = altB }
		end
		self.TargetHUD.MPText:SetTextColor(info.r, info.g, info.b)

		if(targetfriend) then
			self.TargetHUD.HPText:SetTextColor(0, 1, 0)
		else
			self.TargetHUD.HPText:SetTextColor(1, 0, 0)
		end

		-- The name of the target should be colored differently if it's a player or if
		--   it's a mob
		local color = self:GetUnitClassColorHex("target")
		local decoration_l, decoration_r = "", ""
		if self:CanCompareUnitTokens("target", "focus") then
			local ok = pcall(function()
				if UnitIsUnit("target", "focus") then
					decoration_l = "|cffffffff>>|r "
					decoration_r = " |cffffffff<<|r"
				end
			end)
		end
		local name = UnitName("target")
		if self:IsSecretValue(name) then
			-- decorations and guild suffix are lost - can't concatenate a secret
			self:SetSecretUnitName(self.TargetHUD.Name, "target", name)
		elseif (color and UnitIsPlayer("target")) then
			-- Is target in a guild?
			local guild, _, _ = GetGuildInfo("target")

			-- Color the target name based on class since we have a player targeted
			self.TargetHUD.Name:SetTextColor(1, 1, 1)
			if(not self:IsSecretValue(guild) and guild and ArcHUD.db.profile.ShowGuild) then
				self.TargetHUD.Name:SetText(decoration_l.."|cff"..color..(name or "").." <"..guild..">".."|r"..decoration_r)
			else
				self.TargetHUD.Name:SetText(decoration_l.."|cff"..color..(name or "").."|r"..decoration_r)
			end
		else
			-- Color the target name based on reaction (red to green) since we have a
			--   mob targeted
			local reaction = self.RepColor[UnitReaction("target","player")]
			self.TargetHUD.Name:SetTextColor(1, 1, 1)
			if(reaction) then
				self.TargetHUD.Name:SetText(decoration_l.."|cff"..reaction..(name or "").."|r"..decoration_r)
			else
				self.TargetHUD.Name:SetText(decoration_l..(name or "")..decoration_r)
			end
		end

		-- Show clickable nameplate only if the target is a friendly player and not self
		--[[if(UnitIsPlayer("target") and targetfriend and not UnitIsUnit("player", "target")) then
			self.NamePlates.Target:Show()
		else
			self.NamePlates.Target:Hide()
		end]]

		if(self.db.profile.ShowBuffs) then
			-- Update buffs and debuffs for the target
			self:TargetAuras(nil, "target")
		end

		self:UpdateFaction("target")
		self:UpdateRaidTargetIcon()
		self:PLAYER_FLAGS_CHANGED("target")

		-- Only on a real target change: TargetUpdate also runs every second from UpdateTargetTarget
		if(self.BlizzTargetHidden and not self.updating and event == "PLAYER_TARGET_CHANGED") then
			if(UnitIsEnemy("target", "player")) then
				PlaySound(SOUNDKIT.IG_CREATURE_AGGRO_SELECT) -- igCreatureAggroSelect
			elseif(UnitIsFriend("player", "target")) then
				PlaySound(SOUNDKIT.IG_CHARACTER_NPC_SELECT) -- igCharacterNPCSelect
			else
				PlaySound(SOUNDKIT.IG_CREATURE_NEUTRAL_SELECT) -- igCreatureNeutralSelect
			end
		end

		self:SetNameplateVisible(self.Nameplates.target, true) -- hidden on target loss
		self.Nameplates.target:Enable()
	else
		-- We didn't have anything targeted or ArcHUD is disabled so lets hide the
		--   target frame again
		if(self.BlizzTargetHidden and not self.updating and event == "PLAYER_TARGET_CHANGED") then
			PlaySound(SOUNDKIT.INTERFACE_SOUND_LOST_TARGET_UNIT) -- INTERFACESOUND_LOSTTARGETUNIT
		end
		if (self.TargetHUD.locked) then
			self.TargetHUD:SetAlpha(0)
		else
			self.TargetHUD:SetAlpha(1)
		end
		
		self.TargetHUD.Model:Hide()

		self:StopTimer("UpdateTargetPower")
		--self.Nameplates.target:EnableMouse(false)
		self.Nameplates.target:SetAlpha(0)
		self:SetNameplateVisible(self.Nameplates.target, false)
		self.Nameplates.target:Disable()
	end
end

----------------------------------------------
-- TargetAuras()
----------------------------------------------
-- 12.1 (PTR 3 / build 68412) restricts aura data: the index/slot/instanceID
-- accessors RAISE rather than returning nil when the unit's auras are secret and
-- we are tainted ("Auras cannot be accessed when secret while tainted by
-- 'ArcHUD3'"), so a nil check cannot guard them.
--
-- This is deliberately retried on every update rather than latched off, because
-- the restriction is per-call: auras are readable in plenty of situations (the
-- fully-secret UNIT_AURA payloads are a combat thing), so normal display keeps
-- working whenever the client allows it.
--
-- Only the secrecy refusal is swallowed. Any other error is a genuine bug and is
-- re-raised, so this cannot quietly blank the aura display for an unrelated
-- reason.
--
-- The long-term fix is not this guard: 12.1 adds AuraContainer/AuraButton frame
-- types (SetUnit + AddAuraGroup(groupKey, filterString, options)) as the
-- sanctioned replacement for enumerating auras by index. Migrating TargetAuras
-- to those keeps the feature on 12.1 properly.
local function fetchAura(getter, unit, index, filter)
	if (not getter) then return nil, true end

	-- The restriction is retail 12.1+ only - auras are never secret on the Classic
	-- flavours, so call straight through there rather than wrapping up to 80 calls
	-- per TargetAuras pass (which itself runs on UNIT_AURA and on a timer).
	if (not ArcHUD.isMidnight) then
		return getter(unit, index, filter), false
	end

	local ok, res = pcall(getter, unit, index, filter)
	if (ok) then return res, false end
	if (type(res) == "string" and (res:find("secret") or res:find("tainted"))) then
		return nil, true -- restricted right now; try again next update
	end
	error(res, 0)
end

function ArcHUD:TargetAuras(event, arg1)
	if(not arg1 == "target") then return end

	-- On 12.1+ the index accessors raise while auras are secret, so hand the whole
	-- job to AuraContainer (AuraContainers.lua) - the engine drives the buttons and
	-- no aura data reaches Lua. Falls through to the index path when unsupported.
	-- No refresh here on purpose: the container tracks the unit and its auras
	-- itself, and it is driven by PLAYER_TARGET_CHANGED in AuraContainers.lua.
	-- Refreshing per call re-assigned every aura and replayed the Cooldown bling.
	if (self.EnsureAuraContainers and self:EnsureAuraContainers()) then
		return
	end

	local unit = "target"
	local i, color
	local filter = ""

	if (self.db.profile.ShowOnlyBuffsCastByPlayer) then
		filter = "PLAYER"
	end

	-- buffs
	for i = 1, 40 do
		local aura, blocked = fetchAura(C_UnitAuras.GetBuffDataByIndex, unit, i, filter)
		button = self.TargetHUD["Buff"..i]
		if (blocked) then
			-- auras are unreadable for this unit; clear the rest and stop
			for j = i, 40 do
				local b = self.TargetHUD["Buff"..j]
				if (b) then b:Hide() end
			end
			break
		end
		if (aura) then
			local buff = aura.icon
			local count = aura.applications
			local duration = aura.duration
			button.Icon:SetTexture(buff)
			button:Show()
			button.unit = unit

			if count then
				if ArcHUD.isMidnight then button.Count:SetAlpha(count) end -- this clamps to [0, 1] automatically
				button.Count:SetText(count)
				button.Count:Show()
				button.Count:SetPoint("CENTER", button, "CENTER", 2, 0)
			else
				button.Count:Hide()
			end

			if(duration) then
				local durationObject = C_UnitAuras.GetAuraDuration(unit, aura.auraInstanceID)
				if durationObject then
					button.Cooldown:SetCooldownFromDurationObject(durationObject)
					button.Cooldown:SetReverse(not self.db.profile.ReverseBuffCooldowns)
				else
					button.Cooldown:Hide()
				end
			else
				button.Cooldown:Hide()
			end
		else
			button:Hide()
		end
	end

	-- debuffs
	for i = 1, 40 do
		local aura, blocked = fetchAura(C_UnitAuras.GetDebuffDataByIndex, unit, i, filter)
		button = self.TargetHUD["Debuff"..i]
		if (blocked) then
			for j = i, 40 do
				local b = self.TargetHUD["Debuff"..j]
				if (b) then b:Hide() end
			end
			break
		end
		if (aura) then
			local buff = aura.icon
			local count = aura.applications
			local buffType = aura.dispelType
			local duration = aura.duration
			button.Icon:SetTexture(buff)
			button:Show()
			button.Border:Show()
			button.isdebuff = 1
			button.unit = unit

			-- DebuffTypeColor may not exist in Midnight
			if DebuffTypeColor then
				if ( buffType ) then
					color = DebuffTypeColor[buffType]
				else
					color = DebuffTypeColor["none"]
				end
			else
				-- Fallback color if DebuffTypeColor doesn't exist
				color = {r = 1, g = 0, b = 0} -- Red as default
			end
			button.Border:SetVertexColor(color.r, color.g, color.b)

			if count then
				if ArcHUD.isMidnight then button.Count:SetAlpha(count) end -- this clamps to [0, 1] automatically
				button.Count:SetText(count)
				button.Count:Show()
				button.Count:SetPoint("CENTER", button, "CENTER", 2, 0)
			else
				button.Count:Hide()
			end

			if(duration) then
				local durationObject = C_UnitAuras.GetAuraDuration(unit, aura.auraInstanceID)
				if durationObject then
					button.Cooldown:SetCooldownFromDurationObject(durationObject)
					button.Cooldown:SetReverse(not self.db.profile.ReverseBuffCooldowns)
				else
					button.Cooldown:Hide()
				end
			else
				button.Cooldown:Hide()
			end

		else
			button:Hide()
		end
	end
end

----------------------------------------------
-- SetAuraTooltip()
----------------------------------------------
function ArcHUD:SetAuraTooltip(this)
	if (not this:IsVisible() or (self.db.profile.ShowBuffTooltips == false)) then return end
	if (self.db.profile.HideBuffTooltipsIC and self.PlayerIsInCombat) then return end

	GameTooltip:SetOwner(this, "ANCHOR_BOTTOMRIGHT")
	local unit = this.unit
	if (this.isdebuff == 1) then
		GameTooltip:SetUnitDebuff(unit, this:GetID())
	else
		GameTooltip:SetUnitBuff(unit, this:GetID())
	end
end

----------------------------------------------
-- UpdateTargetPower()
----------------------------------------------
function ArcHUD:UpdateTargetPower()
	if ArcHUD.isMidnight then
		-- 12.0.0+ (Midnight): Protect secret values
		local power, maxPower = UnitPower("target"), UnitPowerMax("target")
		local powerSecret = self:IsSecretValue(power)
		local maxPowerSecret = self:IsSecretValue(maxPower)
		if not powerSecret and not maxPowerSecret then
			if self.db.profile.ShowHealthPowerTextMax then
				self.TargetHUD.MPText:SetText(self:fint(power).."/"..self:fint(maxPower))
			else
				self.TargetHUD.MPText:SetText(self:fint(power))
			end
		else
			-- Values are secret - show percentage only
			local p = self:GetPowerPercent("target")
			local pctInt = math.floor(p * 100)
			self.TargetHUD.MPText:SetText(pctInt.."%")
		end
	else
		-- Pre-12.0.0: Use original system
		if self.db.profile.ShowHealthPowerTextMax then
			self.TargetHUD.MPText:SetText(self:fint(UnitPower("target")).."/"..self:fint(UnitPowerMax("target")))
		else
			self.TargetHUD.MPText:SetText(self:fint(UnitPower("target")))
		end
	end
end

----------------------------------------------
-- UpdateFaction()
----------------------------------------------
function ArcHUD:UpdateFaction(unit)
	--self:LevelDebug(d_info, "UpdateFaction: arg1 = %s, unit = %s", arg1 or "nil", unit or "nil")

	if(not unit and arg1 and arg1 ~= "player") then return end
	if(arg1 and not unit) then unit = arg1 end

	if(unit and unit == "target") then
		local factionGroup = UnitFactionGroup("target")
		-- secret for restricted targets, so check before the "and" chain
		local isPVP = UnitIsPVP("target")
		if(self:IsSecretValue(isPVP)) then isPVP = false end
		if(UnitIsPVPFreeForAll("target")) then
			self.TargetHUD.PVPIcon:SetTexture("Interface\\TargetingFrame\\UI-PVP-FFA")
			self.TargetHUD.PVPIcon:Show()
		elseif(factionGroup and isPVP and factionGroup ~= "Neutral") then
			self.TargetHUD.PVPIcon:SetTexture("Interface\\TargetingFrame\\UI-PVP-"..factionGroup)
			self.TargetHUD.PVPIcon:Show()
		else
			self.TargetHUD.PVPIcon:Hide()
		end
	else
		local factionGroup, factionName = UnitFactionGroup("player");
		local color = self:GetUnitClassColorHex("player")
		if(self.db.profile.ShowPVP and UnitIsPVPFreeForAll("player")) then
			if(not self.PVPEnabled) then
				PlaySound(SOUNDKIT.IG_PVP_UPDATE)
			end
			self.Nameplates.player.Text:SetText("|cffffff00[FFA] |cff"..(color or "ffffff")..(UnitName("player") or "Unknown Entity").."|r")
			self.PVPEnabled = true
		elseif(self.db.profile.ShowPVP and factionGroup and UnitIsPVP("player")) then
			if(not self.PVPEnabled) then
				PlaySound(SOUNDKIT.IG_PVP_UPDATE)
			end
			self.Nameplates.player.Text:SetText("|cffff0000[PVP] |cff"..(color or "ffffff")..(UnitName("player") or "Unknown Entity").."|r")
			self.PVPEnabled = true
		else
			self.Nameplates.player.Text:SetText("|cff"..(color or "ffffff")..(UnitName("player") or "Unknown Entity").."|r")
			self.PVPEnabled = nil
		end
	end
end

----------------------------------------------
-- UpdateRaidTargetIcon()
----------------------------------------------
function ArcHUD:UpdateRaidTargetIcon()
	if(not UnitExists("target")) then self.TargetHUD.RaidTargetIcon:Hide() return end

	-- the index is always secret, so it can't be nil-tested - but nil is never
	-- secret, so a secret index means a marker IS set. SetSpriteSheetCell (via
	-- SetRaidTargetIconTexture) takes secrets.
	local index = GetRaidTargetIndex("target")
	if(self:IsSecretValue(index) or index) then
		SetRaidTargetIconTexture(self.TargetHUD.RaidTargetIcon, index)
		self.TargetHUD.RaidTargetIcon:Show()
	else
		self.TargetHUD.RaidTargetIcon:Hide()
	end
end

----------------------------------------------
-- PLAYER_FLAGS_CHANGED()
----------------------------------------------
function ArcHUD:PLAYER_FLAGS_CHANGED(unit)
	if(arg1 and not unit) then unit = arg1 end
	if(not UnitExists("target")) then self.TargetHUD.LeaderIcon:Hide() return end

	if(unit == "target") then
		-- can't branch on a secret, so stay shown and let SetAlphaFromBoolean
		-- (which takes secrets) do the hiding
		local isLeader = UnitIsGroupLeader("target")
		if(self:IsSecretValue(isLeader)) then
			self.TargetHUD.LeaderIcon:Show()
			self.TargetHUD.LeaderIcon:SetAlphaFromBoolean(isLeader)
		elseif(isLeader) then
			self.TargetHUD.LeaderIcon:SetAlpha(1)
			self.TargetHUD.LeaderIcon:Show()
		else
			self.TargetHUD.LeaderIcon:SetAlpha(1)
			self.TargetHUD.LeaderIcon:Hide()
		end
	end
end

----------------------------------------------
-- UpdatePetNamePlate()
----------------------------------------------
function ArcHUD:UpdatePetNamePlate()
	if(UnitExists("pet")) then
		local color = "00ff00"
		local alpha = self.db.profile.FadeFull
		local happiness = ""
		if ArcHUD.hasPetHappiness then
			-- Forever moved it to C_PetInfo
			happiness, _, _ = (C_PetInfo and C_PetInfo.GetPetHappiness or GetPetHappiness)()
			if(happiness) then
				if(happiness == 1) then
					color = "ff0000"
					happiness = "  :("
					alpha = self.db.profile.FadeIC
				elseif(happiness == 2) then
					color = "ffff00"
					happiness = "  :||"
					alpha = self.db.profile.FadeOOC
				elseif(happiness == 3) then
					color = "00ff00"
					happiness = "  :)"
					alpha = self.db.profile.FadeFull
				end
			else
				happiness = ""
			end
		end
		self.Nameplates.pet.alpha = alpha
		if ((not self.Nameplates.pet.state)) then
			ArcHUDRingTemplate.SetRingAlpha(self.Nameplates.pet, alpha)
		end
		self.Nameplates.pet.Text:SetText("|cff"..color..UnitName("pet")..happiness.."|r")
		self.Nameplates.pet.disabled = false
	else
		self.Nameplates.pet:Disable()
		self.Nameplates.pet.disabled = true
		self.Nameplates.pet:SetAlpha(0)
	end
end

----------------------------------------------
-- UpdateTargetTarget()
----------------------------------------------
function ArcHUD:UpdateTargetTarget()
	-- Refresh main target frame when we have a target (catches missed PLAYER_TARGET_CHANGED)
	if UnitExists("target") and self.db.profile.TargetFrame then
		self:TargetUpdate()
	end

	-- Handle Target's Target
	if(UnitExists("targettarget") and self.db.profile.TargetTarget) then
		local color = self:GetUnitClassColorHex("targettarget")
		local decoration = ""
		if self:CanCompareUnitTokens("targettarget", "focus") then
			local ok = pcall(function()
				if UnitIsUnit("targettarget", "focus") then
					decoration = "|cffffffff>|r "
				end
			end)
		end
		local name = UnitName("targettarget")
		if self:IsSecretValue(name) then
			self:SetSecretUnitName(self.TargetHUD.Target.Name, "targettarget", name)
		elseif (color and UnitIsPlayer("targettarget")) then
			self.TargetHUD.Target.Name:SetTextColor(1, 1, 1)
			self.TargetHUD.Target.Name:SetText(decoration.."|cff"..color..(name or "").."|r")
		else
			local reaction = self.RepColor[UnitReaction("targettarget","player")]
			self.TargetHUD.Target.Name:SetTextColor(1, 1, 1)
			if(reaction) then
				self.TargetHUD.Target.Name:SetText(decoration.."|cff"..reaction..(name or "").."|r")
			else
				self.TargetHUD.Target.Name:SetText(decoration..(name or ""))
			end
		end

		local info = {}
		if (UnitPowerType("targettarget") == 0) then
			info = { r = 0.00, g = 1.00, b = 1.00 }
		else
			-- powerType can be nil (unit died/out of range) and PowerBarColor has
			-- no entry for every type - fall back so info.r below is safe
			info = PowerBarColor[UnitPowerType("targettarget")] or { r = 1.00, g = 1.00, b = 1.00 }
		end
		self.TargetHUD.Target.MPText:SetTextColor(info.r, info.g, info.b)

		if(UnitIsFriend("player","targettarget")) then
			self.TargetHUD.Target.HPText:SetTextColor(0, 1, 0)
		else
			self.TargetHUD.Target.HPText:SetTextColor(1, 0, 0)
		end
		if(UnitIsDead("targettarget") or UnitIsGhost("targettarget")) then
			self.TargetHUD.Target.HPText:SetText("Dead")
		else
			if ArcHUD.isMidnight then
				-- 12.0.0+ (Midnight): Protect secret values
				local p = self:GetHealthPercent("targettarget")
				local pctInt = math.floor(p * 100)
				self.TargetHUD.Target.HPText:SetText(pctInt.."%")
			else
				-- Pre-12.0.0: Use original system
				self.TargetHUD.Target.HPText:SetText(math.floor(UnitHealth("targettarget")/UnitHealthMax("targettarget")*100).."%")
			end
		end

		if ArcHUD.isMidnight then
			-- 12.0.0+ (Midnight): Protect secret values
			local maxPower = UnitPowerMax("targettarget")
			local maxPowerSecret = self:IsSecretValue(maxPower)
			if not maxPowerSecret and maxPower > 0 then
				local p = self:GetPowerPercent("targettarget")
				local pctInt = math.floor(p * 100)
				self.TargetHUD.Target.MPText:SetText(pctInt.."%")
			else
				local p = self:GetPowerPercent("targettarget")
				if p and not self:IsSecretValue(p) then
					local pctInt = math.floor(p * 100)
					if pctInt > 0 then
						self.TargetHUD.Target.MPText:SetText(pctInt.."%")
					else
						self.TargetHUD.Target.MPText:SetText(" ")
					end
				else
					self.TargetHUD.Target.MPText:SetText(" ")
				end
			end
		else
			-- Pre-12.0.0: Use original system
			if (UnitPowerMax("targettarget") > 0) then
				self.TargetHUD.Target.MPText:SetText(math.floor(UnitPower("targettarget")/UnitPowerMax("targettarget")*100).."%")
			else
				self.TargetHUD.Target.MPText:SetText(" ")
			end
		end
		self.TargetHUD.Target:SetAlpha(1)
		self:SetNameplateVisible(self.Nameplates.targettarget, true)
		self.Nameplates.targettarget:Enable()
	else
		-- Always hide and disable when TargetTarget is off so no ghost tooltip/click
		self.TargetHUD.Target:SetAlpha(0)
		--self.Nameplates.targettarget:EnableMouse(false)
		self.Nameplates.targettarget:SetAlpha(0)
		self:SetNameplateVisible(self.Nameplates.targettarget, false)
		self.Nameplates.targettarget:Disable()
	end

	-- Handle Target's Target's Target
	if(UnitExists("targettargettarget") and self.db.profile.TargetTargetTarget) then
		local color = self:GetUnitClassColorHex("targettargettarget")
		local decoration = ""
		if self:CanCompareUnitTokens("targettargettarget", "focus") then
			local ok = pcall(function()
				if UnitIsUnit("targettargettarget", "focus") then
					decoration = "|cffffffff>|r "
				end
			end)
		end
		local name = UnitName("targettargettarget")
		if self:IsSecretValue(name) then
			self:SetSecretUnitName(self.TargetHUD.TargetTarget.Name, "targettargettarget", name)
		elseif (color and UnitIsPlayer("targettargettarget")) then
			self.TargetHUD.TargetTarget.Name:SetTextColor(1, 1, 1)
			self.TargetHUD.TargetTarget.Name:SetText(decoration.."|cff"..color..(name or "").."|r")
		else
			local reaction = self.RepColor[UnitReaction("targettargettarget","player")]
			self.TargetHUD.TargetTarget.Name:SetTextColor(1, 1, 1)
			if(reaction) then
				self.TargetHUD.TargetTarget.Name:SetText(decoration.."|cff"..reaction..(name or "").."|r")
			else
				self.TargetHUD.TargetTarget.Name:SetText(decoration..(name or ""))
			end
		end

		local info = {}
		if (UnitPowerType("targettargettarget") == 0) then
			info = { r = 0.00, g = 1.00, b = 1.00 }
		else
			info = PowerBarColor[UnitPowerType("targettargettarget")] or { r = 1.00, g = 1.00, b = 1.00 }
		end
		self.TargetHUD.TargetTarget.MPText:SetTextColor(info.r, info.g, info.b)

		if(UnitIsFriend("player","targettargettarget")) then
			self.TargetHUD.TargetTarget.HPText:SetTextColor(0, 1, 0)
		else
			self.TargetHUD.TargetTarget.HPText:SetTextColor(1, 0, 0)
		end
		if(UnitIsDead("targettargettarget") or UnitIsGhost("targettargettarget")) then
			self.TargetHUD.TargetTarget.HPText:SetText("Dead")
		else
			if ArcHUD.isMidnight then
				-- 12.0.0+ (Midnight): Protect secret values
				local p = self:GetHealthPercent("targettargettarget")
				local pctInt = math.floor(p * 100)
				self.TargetHUD.TargetTarget.HPText:SetText(pctInt.."%")
			else
				-- Pre-12.0.0: Use original system
				self.TargetHUD.TargetTarget.HPText:SetText(math.floor(UnitHealth("targettargettarget")/UnitHealthMax("targettargettarget")*100).."%")
			end
		end

		if ArcHUD.isMidnight then
			-- 12.0.0+ (Midnight): Protect secret values
			local maxPower = UnitPowerMax("targettargettarget")
			local maxPowerSecret = self:IsSecretValue(maxPower)
			if not maxPowerSecret and maxPower > 0 then
				local p = self:GetPowerPercent("targettargettarget")
				local pctInt = math.floor(p * 100)
				self.TargetHUD.TargetTarget.MPText:SetText(pctInt.."%")
			else
				local p = self:GetPowerPercent("targettargettarget")
				if p and not self:IsSecretValue(p) then
					local pctInt = math.floor(p * 100)
					if pctInt > 0 then
						self.TargetHUD.TargetTarget.MPText:SetText(pctInt.."%")
					else
						self.TargetHUD.TargetTarget.MPText:SetText(" ")
					end
				else
					self.TargetHUD.TargetTarget.MPText:SetText(" ")
				end
			end
		else
			-- Pre-12.0.0: Use original system
			if (UnitPowerMax("targettargettarget") > 0) then
				self.TargetHUD.TargetTarget.MPText:SetText(math.floor(UnitPower("targettargettarget")/UnitPowerMax("targettargettarget")*100).."%")
			else
				self.TargetHUD.TargetTarget.MPText:SetText(" ")
			end
		end
		self.TargetHUD.TargetTarget:SetAlpha(1)
		self:SetNameplateVisible(self.Nameplates.targettargettarget, true)
		self.Nameplates.targettargettarget:Enable()
	else
		-- Always hide and disable when TargetTargetTarget is off so no ghost tooltip/click
		self.TargetHUD.TargetTarget:SetAlpha(0)
		--self.Nameplates.targettargettarget:EnableMouse(false)
		self.Nameplates.targettargettarget:SetAlpha(0)
		self:SetNameplateVisible(self.Nameplates.targettargettarget, false)
		self.Nameplates.targettargettarget:Disable()
	end
end

----------------------------------------------
-- UpdateFonts()
----------------------------------------------
function ArcHUD:UpdateFonts(tbl)
	local update = false
    for k,v in pairs(tbl) do
        if(type(v) == "table") then
			if(v.GetFont) then
				local fontName, fontSize, fontFlags = v:GetFont()
				if(fontName) then
					self:LevelDebug(d_notice, "UpdateFonts: fontName = %s, localeFont = %s", fontName, L["FONT"])
				end
				if(fontName and not string.find(fontName, L["FONT"])) then
					v:SetFont("Fonts\\"..L["FONT"], fontSize, fontFlags)
					update = true
				end
			end
            self:UpdateFonts(v)
        end
    end
	if(update) then
		self:LevelDebug(d_notice, "Fonts updated")
	end
end

----------------------------------------------
-- Event Handler
----------------------------------------------
function ArcHUD:EventHandler(event, arg1)
	if (event == "UNIT_DISPLAYPOWER") then
		local info = {}
		if (arg1 == "target") then
			if (UnitPowerType(arg1) == 0) then
				info = { r = 0.00, g = 1.00, b = 1.00 }
			else
				info = PowerBarColor[UnitPowerType(arg1)] or { r = 1.00, g = 1.00, b = 1.00 }
			end
			self.TargetHUD.MPText:SetTextColor(info.r, info.g, info.b)
		end

	elseif (event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH") then
		if (arg1 == "target") then
			if ArcHUD.isMidnight then
				-- 12.0.0+ (Midnight): Protect secret values
				local health, maxHealth = UnitHealth(arg1), UnitHealthMax(arg1)
				local healthSecret = self:IsSecretValue(health)
				local maxHealthSecret = self:IsSecretValue(maxHealth)
				if not healthSecret and not maxHealthSecret then
					if self.db.profile.ShowHealthPowerTextMax then
						self.TargetHUD.HPText:SetText(self:fint(health).."/"..self:fint(maxHealth))
					else
						self.TargetHUD.HPText:SetText(self:fint(health))
					end
				else
					-- Values are secret - show percentage only
					local p = self:GetHealthPercent(arg1)
					local pctInt = math.floor(p * 100)
					self.TargetHUD.HPText:SetText(pctInt.."%")
				end
			else
				-- Pre-12.0.0: Use original system
				if self.db.profile.ShowHealthPowerTextMax then
					self.TargetHUD.HPText:SetText(self:fint(UnitHealth(arg1)).."/"..self:fint(UnitHealthMax(arg1)))
				else
					self.TargetHUD.HPText:SetText(self:fint(UnitHealth(arg1)))
				end
			end
		end

	elseif(event == "PLAYER_ENTERING_WORLD") then
		self.PlayerIsInCombat = false
		self.PlayerIsRegenOn = true

	else
		if (arg1 == "target") then
			if ArcHUD.isMidnight then
				-- 12.0.0+ (Midnight): Protect secret values
				local power, maxPower = UnitPower(arg1), UnitPowerMax(arg1)
				local powerSecret = self:IsSecretValue(power)
				local maxPowerSecret = self:IsSecretValue(maxPower)
				if not powerSecret and not maxPowerSecret then
					self.TargetHUD.MPText:SetText(self:fint(power).."/"..self:fint(maxPower))
				else
					-- Values are secret - show percentage only
					local p = self:GetPowerPercent(arg1)
					local pctInt = math.floor(p * 100)
					self.TargetHUD.MPText:SetText(pctInt.."%")
				end
			else
				-- Pre-12.0.0: Use original system
				self.TargetHUD.MPText:SetText(self:fint(UnitPower(arg1)).."/"..self:fint(UnitPowerMax(arg1)))
			end
		end
	end
end

----------------------------------------------
-- PLAYER_UPDATE_RESTING()
----------------------------------------------
function ArcHUD:PLAYER_UPDATE_RESTING()
	if(self.db.profile.ShowResting) then
		self.Nameplates.player.Resting:SetText(IsResting() and "Resting" or "")
	else
		self.Nameplates.player.Resting:SetText("")
	end
end

----------------------------------------------
-- CombatStatus()
----------------------------------------------
function ArcHUD:CombatStatus(event, arg1, arg2)
	self:LevelDebug(d_info, "CombatStatus: event = " .. event)

	if(event == "PLAYER_ENTER_COMBAT" or event == "PLAYER_REGEN_DISABLED") then
		self.PlayerIsInCombat = true
		if(event == "PLAYER_REGEN_DISABLED") then
			self.PlayerIsRegenOn = false
		end
	elseif(event == "PLAYER_LEAVE_COMBAT" or event == "PLAYER_REGEN_ENABLED") then
		if(event == "PLAYER_LEAVE_COMBAT" and self.PlayerIsRegenOn) then
			self.PlayerIsInCombat = false
		elseif(event == "PLAYER_REGEN_ENABLED") then
			self.PlayerIsInCombat = false
			self.PlayerIsRegenOn = true
		end
	elseif(event == "PET_ATTACK_START") then
		self.PetIsInCombat = true
	elseif(event == "PET_ATTACK_STOP") then
		self.PetIsInCombat = false
	end
end

----------------------------------------------
-- Register a timer
----------------------------------------------
function ArcHUD:RegisterTimer(name, callback, delay, arg, repeating)
	self.timers[name] = {func = callback, delay = delay, arg = arg, repeating = repeating}
end

----------------------------------------------
-- Start a registered timer
----------------------------------------------
function ArcHUD:StartTimer(name)
	local t = self.timers[name]
	if (t) then
		if not (t.active and (t.repeating or GetTime()-t.startTime < t.delay)) then
			if (t.repeating) then
				self.timers[name].handle = self:ScheduleRepeatingTimer(t.func, t.delay, t.arg)
				self.timers[name].active = true
				--self:LevelDebug(d_warn, "Started repeating timer "..name..", handle "..tostring(self.timers[name].handle))
			else
				self.timers[name].handle = self:ScheduleTimer(t.func, t.delay, t.arg)
				self.timers[name].active = true
				self.timers[name].startTime = GetTime()
				--self:LevelDebug(d_warn, "Started single-shot timer "..name..", handle "..tostring(self.timers[name].handle))
			end
		end
	else
		self:LevelDebug(d_warn, "WARN: Tried to start unregistered timer (name "..name..")")
	end
end

----------------------------------------------
-- Stop a registered timer
----------------------------------------------
function ArcHUD:StopTimer(name)
	local t = self.timers[name]
	if (t) then
		if (t.active) then
			if (not self:CancelTimer(t.handle, true)) then
				self:LevelDebug(d_warn, "WARN: Tried to cancel invalid timer handle (name "..name..")")
			--else
				--self:LevelDebug(d_warn, "Stopped "..name..", handle "..tostring(t.handle))
			end
			self.timers[name].handle = nil
			self.timers[name].active = nil
		end
	else
		self:LevelDebug(d_warn, "WARN: Tried to cancel unregistered timer (name "..name..")")
	end
end

----------------------------------------------
-- List timers
----------------------------------------------
function ArcHUD:TimersPrintPerf()
	for n,t in pairs(self.timers) do
		self:LevelDebug(d_warn, n..": delay "..t.delay..
			", repeat "..tostring(t.repeating)..
			", active "..tostring((t.repeating and t.active) or (t.active and GetTime()-t.startTime <= t.delay)))
	end
end

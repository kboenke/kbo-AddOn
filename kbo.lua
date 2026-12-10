-----------------
-- General Stuff
-----------------
kbo = {
	FRAME = CreateFrame("Frame"),
	VERSION = "2.5.12",
	GUILD_ROSTER_ENABLED = kboConfig.GUILD_ROSTER_ENABLED,
	REALMSUFFIX = "-".. GetRealmName(),
	focuscolor = "|cffffff00",
}

-- Saved Variables
kboData_Lastlogin = nil;
kboData_Settings = {};

-- Standard-output
function kbo:PrintMessage(message)
	DEFAULT_CHAT_FRAME:AddMessage("|cffffffe0kbo:|r ".. message);
end

-- Debug-output
function kbo:PrintDebug(message)
	if kbo.Data:IsDebug() then kbo:PrintMessage("|cffFFC125".. message .."|r"); end
end

-- Helper functions
function kbo:ContainsString(haystack, needle, strict)
	local _strict = (strict == true) and true or false;
	if _strict then return (haystack == needle)
	elseif string.find(haystack, needle) then return true; else return false;
	end
end
function kbo:ContainsKey(haystack, needle, strict)
	local _strict = (strict == true) and true or false;
	for key in pairs(haystack) do if kbo:ContainsString(key, needle, _strict) then return true; end end
	return false;
end
function kbo:ContainsValue(haystack, needle, strict)
	local _strict = (strict == true) and true or false;
	for key, value in pairs(haystack) do if kbo:ContainsString(value, needle, _strict) then return true; end end
	return false;
end
function kbo:IsToday(timestamp)
	return date("%j") == date("%j", timestamp); -- Using day-of-year as granularity
end
function kbo:SanitizeName(name)
	return string.lower(string.gsub(name, kbo.REALMSUFFIX, ""));
end
function kbo:RoundNumber(number)
	local _number = number * 10;
	_number = _number + 0.5 - (_number + 0.5) % 1
	return _number / 10;
end
function kbo:Highlight(message)
	return string.format("%s%s|r", kbo.focuscolor, message);
end
function kbo:GetQuestLink(questID)
	local title = C_QuestLog.GetTitleForQuestID(questID);
	local format = "|cffffff00|Hquest:".. questID .."|h[%s]|h|r"; 
	if title then
		return string.format(format, title);
	else
		return string.format(format, "Quest ".. questID);
	end
end

-----------------
-- Data Handling
-----------------
kbo.Data = {};

-- Event function for Player-Login
function kbo.Data:OnLogin()
	kbo.Data = KboData:New();
	if kboData_Lastlogin == nil then kbo.Data:Initialize(); end
	kbo.Data:UpdateLogin();
end


-----------------
-- Compartment Functionality
-----------------
kbo.Compartment = {};

function kbo.Compartment:Register()
	AddonCompartmentFrame:RegisterAddon({
		text = "kbo",
		icon = "Interface\\AddOns\\kbo\\kbo",
		notCheckable = true,
		registerForAnyClick = true,
		func = function(_, menuInputData)
			kbo.Compartment:OnClick(menuInputData.buttonName)
		end,
	})
end

function kbo.Compartment:OnClick(buttonName)
	if buttonName == "RightButton" then
		ReloadUI();
	else
		Settings.OpenToCategory(kboConfig.Category:GetID());
	end
end


-----------------
-- Events
-----------------
kbo.Events = {};

-- Declare event-handling functions
function kbo.Events:ADDON_LOADED(addon)
	if addon == "kbo" then
		kbo.Data:OnLogin();
		kboConfig:Initialize();
		kbo.Compartment:Register();
	end
end
function kbo.Events:PLAYER_LOGIN(...)
	C_Timer.After(10, function()
		kbo.Gruppe6:OnLogin();
		kbo.Greet:OnLogin();
	end);
	-- Announce settings
	kbo:PrintMessage("Version ".. kbo.VERSION);
	kbo:PrintDebug(string.format("Debug-Messages are %sON|r!", kbo.focuscolor));
end
function kbo.Events:PLAYER_ENTERING_WORLD(...)
end
function kbo.Events:PLAYER_LEAVING_WORLD(...)
	kboData_Lastlogin = kbo.Data:GetLogin();
	kboData_Settings = kbo.Data:GetSettings();
end
function kbo.Events:PLAYER_LOGOUT(...)
	kbo.FRAME:UnregisterAllEvents();
end
function kbo.Events:ACHIEVEMENT_EARNED(achievementID)
	kbo.Slash:AchievementsRemaining();
end
function kbo.Events:CHAT_MSG_SYSTEM(message)
	kbo.Greet:ParseSystemMessage(message);
end
function kbo.Events:CHAT_MSG_CHANNEL(message, author, _, _, target, flags, _, channelnumber, channelname, ...)
	if channelname == kbo.Gruppe6:GetChannel() then kbo.Gruppe6:ParseMessage(message, author); end
end
--function kbo.Events:CHAT_MSG_CHANNEL_JOIN(_, name, _, _, channelnumber, channelname)
--	if channelname == gruppe6_Channel then Greet_WelcomeMessage(name); end
--end
function kbo.Events:PLAYER_GUILD_UPDATE(...)
	kbo.Data:UpdateRoster();
end
function kbo.Events:PLAYER_DEAD(...)
	kbo.Gruppe6:OnDead();
end
function kbo.Events:PLAYER_CONTROL_LOST()
	C_Timer.After(0.5, function()
		if UnitOnTaxi("player") then
			kbo.Transport:StartTimer();
		end
	end);
end
function kbo.Events:PLAYER_CONTROL_GAINED()
	if kbo.Transport.FlightTimer ~= 0 then
		kbo.Transport:StopTimer();
	end
end

-- Hook event-handlers
kbo.FRAME:SetScript("OnEvent", function(self, event, ...) kbo.Events[event](self, ...); end)
kbo.FRAME:UnregisterAllEvents();
for eventhandler in pairs(kbo.Events) do
	local rosterEvent = eventhandler == "PLAYER_GUILD_UPDATE" or eventhandler == "ACHIEVEMENT_EARNED";
	if not rosterEvent or kbo.GUILD_ROSTER_ENABLED then
		kbo.FRAME:RegisterEvent(eventhandler);
	end
end


-----------------
-- Commandline functions
-----------------
kbo.Slash = {};
SLASH_kbo1 = "/kbo";

-- Define slash-commands
local function SlashHandler(msg, editBox)
	if msg == nil or msg == "" then msg = "help" end
	-- Extract information
	local _msg, args = msg:match("^(%S*)%s*(.-)$");
	_msg = string.lower(_msg);
	-- Standard actions
	if _msg == "achievements" then
		kbo.Slash:AchievementLeaderboard();
	elseif _msg == "astats" then
		kbo.Slash:AchievementsRemaining();
	elseif _msg == "equip" then
		kbo.Slash:EquipmentCheck();
	elseif _msg == "quests" then
		kbo.Slash:QuestQueue();
	elseif _msg == "qstatus" then
		local _questid = (args ~= "") and args or "1337";
		kbo.Slash:QuestStatus(_questid);
	elseif _msg == "stats" then
		kbo.Slash:MyStats();
	elseif _msg == "todo" then
		kbo.Slash:Todo();
	elseif _msg == "twinks" then
		kbo.Slash:TwinkLeaderboard();
	elseif _msg == "who" or _msg == "whois" then
		local _charactername = (args ~= "") and args or "Kabori";
		kbo.Slash:WhoIs(_charactername);
	elseif _msg == "help" or _msg == "?" then
		kbo:PrintMessage(kbo.focuscolor .."achievements|r print achievement ranking for guild.");
		kbo:PrintMessage(kbo.focuscolor .."astats|r show achievment-progress.");
		kbo:PrintMessage(kbo.focuscolor .."equip|r analyse equiped items.");
		kbo:PrintMessage(kbo.focuscolor .."quests|r status of quest-queue.");
		kbo:PrintMessage(kbo.focuscolor .."qstatus <id>|r returns wether or not this quest has been done.");
		kbo:PrintMessage(kbo.focuscolor .."stats|r list most important player-statistics.");
		kbo:PrintMessage(kbo.focuscolor .."twinks|r twink-leaderboard.");
		kbo:PrintMessage(kbo.focuscolor .."whois <name>|r show who the player behind that character is.");
	elseif _msg == "config" then
		Settings.OpenToCategory(kboConfig.Category:GetID());
	-- Debug actions
	elseif _msg == "resetlastonline" then
		if kbo.Data:IsDebug() then kbo.Data:UpdatLogin(); end
	elseif _msg == "resetguild" then
		if kbo.Data:IsDebug() then
			kbo.Data:Initialize();
			kbo:PrintMessage("Player-Data has been reset");
			if kbo.GUILD_ROSTER_ENABLED then kbo.Data:UpdateRoster(); end
		end
	elseif _msg == "update" then
		if kbo.GUILD_ROSTER_ENABLED then
			kbo.Data:UpdateRoster();
		else
			kbo:PrintMessage("Guild roster features are currently disabled.");
		end
	elseif _msg == "showdata" then
		local _playername = (args ~= "") and args or false;
		if not _playername then
			_lastonline = date("%c", kbo.Data.lastonline);
			_firstlogin = (kbo.Data:IsFirstLoginToday()) and "true" or "false";
			_restored = (kbo.Data.RESTORED) and "true" or "false";
			kbo:PrintMessage(kbo.focuscolor .."lastonline|r ".. _lastonline);
			kbo:PrintMessage(kbo.focuscolor .."firstlogin|r ".. _firstlogin);
			kbo:PrintMessage(kbo.focuscolor .."restored|r ".. _restored);
			kbo:PrintMessage(kbo.focuscolor .."version|r ".. kbo.Data.VERSION);
		else
			local playerdata = kbo.Data:GetPlayerData(_playername);
			if playerdata ~= false then
				kbo:PrintMessage("Data for player " .. _playername);
				for key, val in pairs(playerdata) do
					if key ~= "characters" then kbo:PrintMessage(kbo.focuscolor .. key .." |r ".. val);
					else for _, _character in pairs(val) do kbo:PrintMessage(kbo.focuscolor .."Character|r ".. _character); end
					end
				end
			else kbo:PrintMessage("No such player, '".. _playername .."'."); end
		end
	elseif _msg == "transport" or _msg == "taxi" then
		if kbo.Transport.FlightTimer ~= 0 then
			kbo:PrintMessage(string.format("Flying for %s so far...", kbo:Highlight(kbo.Transport:GetTime(time() - kbo.Transport.FlightTimer))));
		else
			local _total = kbo.Transport:GetTime();
			local _daily = kbo.Transport:GetTime(kbo.Data:GetDailyTransportTimer());
			kbo:PrintMessage(string.format("Spent %s total on the griffin, %s today.", kbo:Highlight(_total), kbo:Highlight(_daily)));
		end
	else
		kbo:PrintMessage(string.format("Unknown command, %s.", kbo:Highlight(_msg)));
	end
end

-- Hook slashcommand
SlashCmdList["kbo"] = SlashHandler

-- How much do I still have to do?
function kbo.Slash:AchievementsRemaining()
	if not kbo.GUILD_ROSTER_ENABLED then
		kbo:PrintMessage("Guild roster features are currently disabled.");
		return;
	end
	-- Update Guild-Roster
	kbo.Data:UpdateRoster();
	if kbo.Data:GetPlayerForCharacter(UnitName("player")) == false then
		kbo:PrintDebug("Guild-Roster not initialized."); return;
	end
	-- Calculate achievements
	local total, completed = GetNumCompletedAchievements();
	local points = GetTotalAchievementPoints(); -- This will be different from data on Guild-Roster!
	local _missing, _relation = total - completed, (completed / total) * 100;
	local _percentage = kbo:RoundNumber(_relation);
	-- Get guild-ranking
	local leaderboard, myPlayer, myRank, nextPoints = kbo.Guild:GetAchievementLeaderboard(), kbo.Data:GetPlayerForCharacter(UnitName("player")), 0, 0;
	for i = 1, #leaderboard, 1 do if leaderboard[i]["playername"] == myPlayer then myRank = i; end end
	local myPoints = leaderboard[myRank]["achievements"]; -- Using data from Guild-Roster for comparison
	if (myRank > 1) then nextPoints = leaderboard[myRank-1]["achievements"]; end
	-- Output
	_output = "%s achievements remaining (%s %% done). Now at ".. kbo.focuscolor .."guild-rank #%s|r, %s points to next rank.";
	kbo:PrintMessage(string.format(_output, _missing, _percentage, myRank, (nextPoints-myPoints)));
end

-- Tell me how many quests I can still accept
function kbo.Slash:QuestQueue()
	local numEntries, numQuests = GetNumQuestLogEntries();
	kbo:PrintMessage(string.format("%s quests active, %s slots free.", numQuests, kbo:Highlight(40-numQuests)));
end

--return information on a given quest
function kbo.Slash:QuestStatus(questID)
	local id = tonumber(questID);
	if id < 1 or id > 4294967295 then kbo:PrintMessage("Invalid quest ID."); return; end
	local _questLink = kbo:GetQuestLink(id);
	if C_QuestLog.IsQuestFlaggedCompleted(id) then
		kbo:PrintMessage("Quest ".. _questLink .." has already been completed.");
	elseif C_QuestLog.IsOnQuest(id) then
		kbo:PrintMessage("Quest ".. _questLink .." is currently in process.");
	else
		kbo:PrintMessage("Quest ".. _questLink .." is out there somewhere waiting for you.");
	end
end

-- Check and list equipment
function kbo.Slash:EquipmentCheck()
	-- Get equipped items
	local items = {};
	local enchantedSlots = {1, 2, 3, 6, 7, 8, 9, 14, 15, 16};
	local equipConfInt, equipConfSpirit = kbo.Data:GetEquipCheck();
	for i = 0, 18, 1 do
		local _invLink = GetInventoryItemLink("player", i);
		if _invLink ~= nil and i ~= 4 then --skipping shirt
			-- Item info is unavailable until cached, so fall back to the inventory link
			local _itemName, _itemLink, _, _baseLevel, _, _, itemSubType = C_Item.GetItemInfo(_invLink);
			_itemLink = _itemLink or _invLink;
			local _itemLevel = C_Item.GetDetailedItemLevelInfo(_invLink) or _baseLevel or 0;
			-- Extract enchant ID from item link (https://wowpedia.fandom.com/wiki/ItemLink)
			local _remark = "";
			local _, _, _enchantID = string.match(_itemLink, "|H([^:]*):([^:]*):([^:]*)");
			-- Check for missing stats when item data is available
			local _stats = C_Item.GetItemStats(_invLink);
			if _stats then
				local hasInt = kbo:ContainsKey(_stats, "^ITEM_MOD_INTELLECT", false);
				local hasSpirit = kbo:ContainsKey(_stats, "^ITEM_MOD_SPIRIT", false);
				if not hasInt and not hasSpirit then _remark = "Wrong stats"; end
			end
			-- Check for missing enchantment on enchantable items (excluding shields)
			if _remark == "" and kbo:ContainsValue(enchantedSlots, i, true) and itemSubType ~= "Shields" then
				if _enchantID == nil or _enchantID == "" or _enchantID == "0" then
					_remark = "Missing enchantment";
				end
			end
			-- Store item
			table.insert(items, {
				name = _itemName or "?",
				link = _itemLink,
				iLvl = _itemLevel,
				slot = i,
				remark = _remark,
			});
		end
	end
	-- Sort equipment by iLvl
	repeat
		local _sorted = true;
		for i = 1, table.getn(items) - 1, 1 do
			local j = i + 1;
			if items[i] and items[i]["iLvl"] < items[j]["iLvl"] then
				local _t = items[i];
				items[i] = items[j];
				items[j] = _t;
				_sorted = false;
			end
		end
	until _sorted
	-- Print everything
	local _avg = GetAverageItemLevel();
	kbo:PrintMessage(string.format("Avergage rating is %s", kbo:Highlight(_avg)));
	for _, item in pairs(items) do
		-- Determine relation to average iLvl
		local _trend = "o ";
		if item["iLvl"] > _avg then _trend = "▲"
		elseif item["iLvl"] < _avg then _trend = "▼" end
		-- Print all items
		kbo:PrintMessage(_trend .. item["iLvl"] .."  ".. item["link"] .." |cFFFF5555".. item["remark"] .."|r");
	end
end

-- Stat-Analysis
function kbo.Slash:MyStats()
	local colorGood, colorTarget, colorBad = "|cff00ff00", "|cffFF4500", "|cffff0000";
	local _critColor, _hasteColor = colorBad, colorBad;
	-- Calculate Stats
	local manaRegenBase, manaRegenCast = GetManaRegen();
	local _versatility = GetCombatRatingBonus(CR_VERSATILITY_DAMAGE_DONE) + GetVersatilityBonus(CR_VERSATILITY_DAMAGE_DONE);
	-- Evaluate Crit-Ratings
	local crit = GetSpellCritChance(2); -- Holy only
	local critMin, critTar, critMax = kbo.Data:GetStatsCrit();
	if crit > critMin then _critColor = colorGood;
	elseif crit > critTar then _critColor = colorTarget;
	elseif crit > critMax then _critColor = colorBad; end
	-- Evaluate Haste-Ratings
	local haste = GetHaste();
	local hasteMin, hasteTar, hasteMax = kbo.Data:GetStatsHaste();
	if haste > hasteMin then _hasteColor = colorGood;
	elseif haste > hasteTar then _hasteColor = colorTarget;
	elseif haste > hasteMax then _hasteColor = colorOver; end
	-- Output
	kbo:PrintMessage(kbo.focuscolor .."1. Intellect|r ".. UnitStat("player", 4));
	kbo:PrintMessage(kbo.focuscolor .."2. Spell-Crit|r ".. _critColor .. kbo:RoundNumber(crit) .."%|r");
	kbo:PrintMessage(kbo.focuscolor .."3. Haste|r ".. _hasteColor .. kbo:RoundNumber(haste) .."%|r");
	kbo:PrintMessage(kbo.focuscolor .."4. Versatility|r ".. kbo:RoundNumber(_versatility) .."%|r");
	kbo:PrintMessage(kbo.focuscolor .."5. Mastery|r ".. kbo:RoundNumber(GetMastery()));
	kbo:PrintMessage(kbo.focuscolor .."Healing Bonus|r ".. kbo:RoundNumber(GetSpellBonusHealing()));
	kbo:PrintMessage(kbo.focuscolor .."Mana Regeneration|r ".. kbo:RoundNumber(manaRegenBase) .." (".. kbo:RoundNumber(manaRegenCast) ..")");
end

-- Achievement Rankings
function kbo.Slash:AchievementLeaderboard()
	if not kbo.GUILD_ROSTER_ENABLED then
		kbo:PrintMessage("Guild roster features are currently disabled.");
		return;
	end
	local leaderboard = kbo.Guild.GetAchievementLeaderboard();
	local _foundme, _me = false, kbo.Data:GetPlayerForCharacter(UnitName("player"));
	kbo:PrintMessage("Achievement-Leaderboard:");
	for i = 1, #leaderboard, 1 do
		if (i <= 5) or (_foundme == false and leaderboard[i]["playername"] == _me) then
			_rank = (leaderboard[i]["playername"] == _me) and kbo.focuscolor .. i ..".|r" or i ..".";
			kbo:PrintMessage(_rank .." |c".. leaderboard[i]["rankcolor"] .. leaderboard[i]["playername"] .."|r (".. leaderboard[i]["achievements"] ..")");
		end
		if leaderboard[i]["playername"] == UnitName("player") then _foundme = true; end
	end
end

-- Todo-List
kboData_Todo = {
	general = {
--		{
--			name = "Feed Ravenous Slime daily",
--			location = "Nazjatar (71.71 25.70)",
--			reason = {}
--		},
--		{
--			name = "Feed Ravenous Slime daily",
--			location = "Nazjatar (54.90 48.70)",
--			reason = {}
--		},
	},
	achievements = {
--		{ name = "|cffffff00|Hachievement:7325:"..strsub(UnitGUID("player"), 3)..":0:0:0:0:0:0:0:0|h[Now I Am the Master]|h|r" },
	},
	instances = {
		{
			name = "Onyxia's Lair",
			boss = "Onyxia",
			items = { "|cffa335ee|Hitem:49636::::::::120:::::|h[Reins of the Onyxian Drake]|h|r" }
		},
		{
			name = "Tempest Keep",
			boss = "Kael'Thas",
			items = { "|cffa335ee|Hitem:32458::::::::120:::::|h[Ashes of Al'ar]|h|r" }
		},
--		{
--			name = "The Eye of Eternity",
--			boss = "Malygos",
--			items = { 
--				"|cffa335ee|Hitem:43952::::::::120:::::|h[Reins of the Azure Drake]|h|r",
--				"|cffa335ee|Hitem:43953::::::::120:::::|h[Reins of the Blue Drake]|h|r"
--			},
--		},
		{
			name = "Vault of Archavon",
			boss = "Archavon (10)",
			items = { "|cffa335ee|Hitem:39639::::::::120:::::|h[Heroes' Redemption Handguards]|h|r" }
		},
		{
			name = "Vault of Archavon",
			boss = "Emalon (10)",
			items = { "|cffa335ee|Hitem:40889::::::::120:::::|h[Furious Gladiator's Bracers of Triumph]|h|r" }
		},
	},
	worldbosses = {
		{
			name = "Galleon",
			item = "|cffa335ee|Hitem:89783::::::::120:::::|h[Son of Galleon's Saddle]|h|r",
			id = 32098
		},
		{
			name = "Sha of Anger",
			item = "|cffa335ee|Hitem:87771::::::::120:::::|h[Reins of the Heavenly Onyx Cloud Serpent]|h|r",
			id = 32099
		},
		{
			name = "Nalak",
			item = "|cffa335ee|Hitem:95057::::::::120:::::|h[Reins of the Thundering Cobalt Cloud Serpent]|h|r",
			id = 32518
		},
		{
			name = "Oondesta",
			item = "|cffa335ee|Hitem:94228::::::::120:::::|h[Reins of the Cobalt Primordial Direhorn]|h|r",
			id = 32519
		},
	},
	quests = {
--		{
--			name = "Weekly: ",
--			quest = "|cffffff00|Hquest:55121:-1|h[The Laboratory of Mardivas]|h|r",
--			id = 55121,
--			reason = "|cffffff00|Hachievement:13699:"..strsub(UnitGUID("player"), 3)..":0:0:0:0:0:0:0:0|h[Periodic Destruction]|h|r",
--		}
		{
			name = "Annoy-o-Tron Gang",
			quest = "|cffffff00|Hquest:55743:-1|h[More Recycling]|h|r",
			id = 55743,
			reason = "|cffffff00|Hachievement:13479:"..strsub(UnitGUID("player"), 3)..":0:0:0:0:0:0:0:0|h[Junkyard Architect]|h|r"
		}
	},
}
function kbo.Slash:Todo()
	-- General stuff
	kbo:PrintMessage(kbo:Highlight("General:"))
	for _, _todo in pairs(kboData_Todo["general"]) do
		kbo:PrintMessage(_todo["name"] .." in " .._todo["location"]);
	end
	-- Achiements
	kbo:PrintMessage(kbo:Highlight("Achievements:"))
	for _, _todo in pairs(kboData_Todo["achievements"]) do
		kbo:PrintMessage(_todo["name"]);
	end
	-- Check instances
	kbo:PrintMessage(kbo:Highlight("Instances:"))
	local instances = {};
	for i = 1, GetNumSavedInstances(), 1 do
		_name, _, _, _, _locked = GetSavedInstanceInfo(i);
		if _locked then table.insert(instances, _name); end
	end
	for _, _todo in pairs(kboData_Todo["instances"]) do
		if not kbo:ContainsValue(instances, _todo["name"]) then
			_items = "";
			for _, _item in pairs(_todo["items"]) do _items = _items .. ", " .. _item; end
			kbo:PrintMessage(_todo["name"] ..": ".. _todo["boss"] .." for ".. string.sub(_items, 3));
		end
	end
	-- Check Quests
	kbo:PrintMessage(kbo:Highlight("Quests:"));
	local quests = GetQuestsCompleted();
	for _, _todo in pairs(kboData_Todo["quests"]) do
		if not kbo:ContainsKey(quests, _todo["id"]) then
			kbo:PrintMessage(_todo["name"] .. _todo["quest"] .." for ".. _todo["reason"]);
		end
	end
	-- Check World Bosses
	kbo:PrintMessage(kbo:Highlight("World Bosses:"))
	local instances = {};
	for _, _todo in pairs(kboData_Todo["worldbosses"]) do
		if not IsQuestFlaggedCompleted(_todo["id"]) then
			kbo:PrintMessage(_todo["name"] .." for ".. _todo["item"]);
		end
	end
end

-- Twinks...
function kbo.Slash:TwinkLeaderboard()
	if not kbo.GUILD_ROSTER_ENABLED then
		kbo:PrintMessage("Guild roster features are currently disabled.");
		return;
	end
	local leaderboard = kbo.Guild.GetTwinkLeaderboard();
	local _l = (#leaderboard > 5) and 5 or #leaderboard;
	kbo:PrintMessage("Twink-Leaderboard:");
	for i = 1, _l, 1 do
		kbo:PrintMessage(i ..". |c".. leaderboard[i]["rankcolor"] .. leaderboard[i]["playername"] .."|r (".. leaderboard[i]["twinkcount"] ..")");
	end
end

-- WhoIs this character?
function kbo.Slash:WhoIs(charactername)
	if not kbo.GUILD_ROSTER_ENABLED then
		kbo:PrintMessage("Guild roster features are currently disabled.");
		return;
	end
	local _playername = kbo.Data:GetPlayerForCharacter(charactername);
	if _playername then
		local _stats = kbo.Data:GetPlayerData(_playername);
		kbo:PrintMessage("|Hplayer:".. charactername .."|h[".. charactername .."]|h is |c".._stats["rankcolor"] .. _playername .."|r.");
	else kbo:PrintMessage("No player for character ".. charactername .."."); end
end


-----------------
-- Gruppe6
-----------------
kbo.Gruppe6 = {
	CHANNEL = "gruppe6",
	CHANNEL_NUMBER = 6,
	deathmessage = "{skull}",
	deathcounter = 0,
}

-- Do some stuff during Login
function kbo.Gruppe6:OnLogin()
	JoinPermanentChannel(kbo.Gruppe6:GetChannel());
	ListChannelByName(kbo.Gruppe6:GetChannel());
end

-- Assume embarassment for your mishaps
function kbo.Gruppe6:OnDead()
	local _deathmessage = kbo.Gruppe6.deathmessage;
	kbo.Gruppe6.deathcounter = kbo.Gruppe6.deathcounter + 1;
	if kbo.Gruppe6.deathcounter > 15 then kbo.Gruppe6:SendMessage(_deathmessage .."..."); else
		kbo.Gruppe6:SendMessage(string.rep(_deathmessage, kbo.Gruppe6.deathcounter)); end
end

-- Standard answers
function kbo.Gruppe6:ParseMessage(msg, author)
	if not kbo.GUILD_ROSTER_ENABLED then return; end
	if kbo.Data:GetPlayerForCharacter(author) == "Lilitu" then
		if kbo:ContainsString(msg, "^Nein[\.!]?$", false) then kbo.Gruppe6:SendMessage("Wohl.");
		elseif kbo:ContainsString(msg, "^Ja[\.!]?$", false) then kbo.Gruppe6:SendMessage("Nein.");
		end
	end
end

-- Return function
function kbo.Gruppe6:GetChannel()
	return kbo.Gruppe6.CHANNEL;
end

-- Send a message to our channel
function kbo.Gruppe6:SendMessage(msg)
	local channelNumber = GetChannelName(kbo.Gruppe6:GetChannel());
	if channelNumber > 0 then
		SendChatMessage(msg, "CHANNEL", nil, channelNumber);
	else
		kbo:PrintDebug("Gruppe6 channel is not available.");
	end
end


-----------------
-- Automated greetings and welcomes
-----------------
kbo.Greet = {};

-- Say Hi - if this is the first time joining today
function kbo.Greet:OnLogin()
	kbo:PrintDebug("Last saved login: " .. date("%c", kbo.Data.lastonline))
	-- Guild
	local greetGuildActive, helloGuild, _ = kbo.Data:GetGreetingsGuild();
	if greetGuildActive == true then
		if kbo.Data:IsFirstLoginToday() then SendChatMessage(helloGuild, "GUILD"); end
	else kbo:PrintDebug("Skipping Guild-Greetings."); end
	-- Gruppe6
	local greetG6Active, helloG6, backG6 = kbo.Data:GetGreetingsGruppe6();
	if greetG6Active == true then
		if kbo.Data:IsFirstLoginToday() then kbo.Gruppe6:SendMessage(helloG6); end
	else kbo:PrintDebug("Skipping Gruppe6-Greetings."); end
end

-- Parse system-messages for online-notifications of guild-members
function kbo.Greet:ParseSystemMessage(message)
	local MATCHSTRING_ONLINENOTIFICATION = ERR_FRIEND_ONLINE_SS:format(".+", "(.+)"):gsub("%[","%%[");
	if message ~= nil then
		local _charname = message:match(MATCHSTRING_ONLINENOTIFICATION);
		if _charname ~= nil then kbo.Greet:WelcomeMessage(_charname); end
	end
end

--- Give a welcome (if the person is just logging in for the first time)
function kbo.Greet:WelcomeMessage(charactername)
	if not kbo.GUILD_ROSTER_ENABLED then return; end
	local greetActive, _, welcomeMessage = kbo.Data:GetGreetingsGuild();
	if greetActive ~= true or welcomeMessage == "" then return; end
	local playername = kbo.Data:GetPlayerForCharacter(charactername);
	if playername then
		local _stats = kbo.Data:GetPlayerData(playername);
		kbo:PrintMessage("|Hplayer:".. charactername .."|h[".. charactername .."]|h is |c".. _stats["rankcolor"] .. playername .."|r.");
		if not kbo:IsToday(_stats["lastonline"]) then
			C_Timer.After(4, function() SendChatMessage(welcomeMessage, "GUILD"); end);
		end
	else kbo:PrintDebug("Unknown character, ".. charactername ..".");
	end
	if kbo.GUILD_ROSTER_ENABLED then kbo.Data:UpdateRoster(); end
end


-----------------
-- Tooltip Hover
-----------------
hooksecurefunc("GameTooltip_SetDefaultAnchor", function(tooltip, parent)
	if kbo.Data:GetTooltipHover() then
		tooltip.kboAnchor = KboData.ANCHORS[kbo.Data:GetTooltipAnchor()] or "ANCHOR_CURSOR";
		tooltip:SetAnchorType(tooltip.kboAnchor, 0, 0);
		tooltip.kboFollow = true;
		tooltip.kboHeight = nil;
	else
		tooltip.kboFollow = nil;
	end
end);

GameTooltip:HookScript("OnUpdate", function(self)
	if not self.kboFollow then return; end
	local owner = self:GetOwner();
	if owner and owner ~= UIParent and not owner:IsMouseOver() then self:Hide(); return; end
	local height = math.floor(self:GetHeight() + 0.5);
	if height ~= self.kboHeight then
		self.kboHeight = height;
		self:SetAnchorType(self.kboAnchor, 0, -(height + 10));
	end
end);
GameTooltip:HookScript("OnHide", function(self) self.kboFollow = nil; end);


-----------------
-- Transportation Timer
-----------------
kbo.Transport = {};
kbo.Transport.FlightTimer = 0;

-- Return the formatted transport time
function kbo.Transport:GetTime(flighttime)
	local seconds = flighttime or kbo.Data:GetTransportTimer();
	local hours = math.floor(seconds / 3600);
	local minutes = math.floor((seconds % 3600) / 60);
	local secs = seconds % 60;
	if hours > 0 then
		return string.format("%02d:%02d:%02d", hours, minutes, secs);
	end
	return string.format("%02d:%02d", minutes, secs);
end

-- Start the transport timer
function kbo.Transport:StartTimer()
	if kbo.Transport.FlightTimer ~= 0 then return; end
	kbo.Transport.FlightTimer = time();
	kbo:PrintDebug("Transport timer started.");
end

-- Stop the transport timer and provide the duration
function kbo.Transport:StopTimer()
	if kbo.Transport.FlightTimer == 0 then return; end
	local flightTime = time() - kbo.Transport.FlightTimer;
	local dailyTime = kbo.Data:GetDailyTransportTimer() + flightTime;
	local totalTime = kbo.Data:GetTransportTimer() + flightTime;
	kbo.Data:SetDailyTransportTimer(dailyTime);
	kbo.Data:SetTransportTimer(totalTime);
	local message = "Travelled for %s. Total flight time today: %s";
	kbo:PrintMessage(string.format(message, kbo:Highlight(kbo.Transport:GetTime(flightTime)), kbo:Highlight(kbo.Transport:GetTime(dailyTime))));
	kbo.Transport.FlightTimer = 0;
end


-----------------
-- Guild stuff
-----------------
kbo.Guild = {};

-- Twink Leaderboard
function kbo.Guild:GetAchievementLeaderboard()
	local leaderboard = kbo.Data:GetAchievementTable();
	-- Sorting
	repeat
		local sorted = true;
		for i = 1, table.getn(leaderboard) - 1, 1 do
			local j = i + 1;
			if leaderboard[i] and leaderboard[i]["achievements"] < leaderboard[j]["achievements"] then
				local _t = leaderboard[i];
				leaderboard[i] = leaderboard[j];
				leaderboard[j] = _t;
				sorted = false;
			end
		end
	until sorted
	return leaderboard;
end

-- Twink Leaderboard
function kbo.Guild:GetTwinkLeaderboard()
	local leaderboard = kbo.Data:GetTwinkcountTable();
	-- Sorting
	repeat
		local sorted = true;
		for i = 1, table.getn(leaderboard) - 1, 1 do
			local j = i + 1;
			if leaderboard[i] and leaderboard[i]["twinkcount"] < leaderboard[j]["twinkcount"] then
				local _t = leaderboard[i];
				leaderboard[i] = leaderboard[j];
				leaderboard[j] = _t;
				sorted = false;
			end
		end
	until sorted
	return leaderboard;
end

-- luacheck fuer GuildPride: findet Syntaxfehler, Tippfehler in Variablennamen und versehentliche
-- globale Variablen. Bewusst NICHT mehr pauschal ignoriert: Gruppe 1xx (globale Variablen).
-- Neue WoW-API-Namen gehoeren in read_globals (nur lesbar), eigene Globale in globals.
std = "lua51"
max_line_length = false
allow_defined_top = true
ignore = {
    "2..", -- unbenutzte Variablen und Argumente (Stilfrage)
    "4..", -- Verdecken von Variablen
    "5..", -- leere Bloecke, unerreichbarer Code
    "6..", -- Leerzeichen und Einrueckung
    "131/SLASH_.*", -- Slash-Befehle werden vom Spiel gelesen, nicht vom Addon
}
exclude_files = { ".github/**" }

-- Eigene Globale: SavedVariables, Slash-Befehle, Schriften und benannte Fenster.
-- GuildPrideDB & Co. werden ueberall veraendert (Tabellenfelder), daher "globals".
globals = {
    "GuildPrideDB", "GuildPrideBackupDB", "GuildPrideRaresDB", "GuildPrideAHDB",
    "ScalesDB", "ScalesCharDB",
    "SLASH_GUILDPRIDE1", "SLASH_GUILDPRIDE2", "SLASH_GPRARES1", "SLASH_GPRARES2", "SLASH_SCALES1",
    "SlashCmdList", "StaticPopupDialogs", "BINDING_HEADER_GUILDPRIDE",
    -- Blizzard-Objekte, an denen das Addon bewusst Felder setzt (Farbwaehler, Chat-Namen)
    "ColorPickerFrame", "ChatFrameUtil",
}

-- Von Blizzard bereitgestellt (WoW Forever, Retail, Classic) und ausgewertet von Addons
read_globals = {
    "GetAchievementInfo", "GetCategoryList", "GetCategoryNumAchievements", "GetNumSavedInstances", "GetSavedInstanceInfo", "C_TransmogCollection",
    "ConfirmLootSlot", "IsMouseButtonDown", "RequestTimePlayed", "SetChatColorNameByClass", "ChatFrame1", "UnitAffectingCombat", "LootSlot", "GetLootSlotInfo", "GetLootMethod", "C_SummonInfo", "PlayerCanTeleport", "AcceptResurrect", "ResurrectGetOfferer", "GetCorpseRecoveryDelay", "C_GameRules", "IsModifiedClick", "GetCVarBool", "QUEST_MONSTERS_KILLED", "CanInspect", "GetInventorySlotInfo", "InspectFrame", "UnitIsVisible", "CheckInteractDistance", "NotifyInspect", "GetUnitName",
    "ATTACHMENTS_MAX_SEND", "AUCTION_EXPIRED_MAIL_SUBJECT", "AUCTION_OUTBID_MAIL_SUBJECT",
    "AUCTION_REMOVED_MAIL_SUBJECT", "AcceptGroup", "AcceptQuest", "AuctionCategories", "AuctionFrame",
    "AuctionFrameAuctions", "AuctionFrameBid", "AuctionFrameBrowse", "AuctionHouseFrame", "Auctionator",
    "BANK_CONTAINER", "BackdropTemplateMixin", "BankFrame", "BattlefieldMapFrame", "BreakUpLargeNumbers",
    "BugGrabber", "BuyMerchantItem", "CANCEL", "CLOSE", "CR_VERSATILITY_DAMAGE_DONE", "C_AddOnProfiler",
    "C_AuctionHouse", "C_BattleNet", "C_CVar", "C_ChallengeMode", "C_Club", "C_Container", "C_CreatureInfo",
    "C_Cursor", "C_DateAndTime", "C_EventUtils", "C_GossipInfo", "C_LFGList", "C_MerchantFrame", "C_Minimap",
    "C_EquipmentSet", "C_MountJournal", "C_MythicPlus", "C_NamePlate", "C_Navigation", "C_PartyInfo", "C_PetJournal",
    "C_Reputation", "C_RestrictedActions", "C_Spell", "C_SuperTrack", "C_TaxiMap", "C_TooltipInfo",
    "C_TradeSkillUI", "C_UnitAuras", "C_VignetteInfo", "CalculateAuctionDeposit", "CanEditGuildInfo",
    "CanEditOfficerNote", "CanEditPublicNote", "CanGuildBankRepair", "CanGuildDemote", "CanGuildInvite",
    "CanGuildPromote", "CanGuildRemove", "CanMerchantRepair", "CanViewOfficerNote", "CancelDuel",
    "CharacterFrame", "ChatEdit_InsertLink", "ChatEdit_UpdateHeader",
    "ChatFrame_AddMessageEventFilter", "ChatFrame_OpenChat", "ChatFrame_SendTell", "ClearCursor",
    "ClearOverrideBindings", "ClickAuctionSellItemButton", "ClickSendMailItemButton",
    "CollapseGuildTradeSkillHeader", "CommunitiesFrame",
    "CompactUnitFrame_UpdateHealthColor", "CompactUnitFrame_UpdateName", "CompleteQuest",
    "ContainerFrameCombinedBags", "ContainerFrameItemButtonMixin", "ContainerFrame_Update", "ConvertToRaid",
    "CreateVector2D", "DEFAULT_CHAT_FRAME", "DELETE", "ERR_CHAT_PLAYER_NOT_FOUND_S", "ERR_GUILD_JOIN_S",
    "ERR_GUILD_LEAVE_S", "ERR_GUILD_REMOVE_SS", "EventRegistry", "ExpandGuildTradeSkillHeader",
    "FACTION_STANDING_INCREASED", "FACTION_STANDING_INCREASED_GENERIC", "FlightMapFrame", "FriendsFrame",
    "GROUP_FINDER_CATEGORY_ID_DUNGEONS", "GameFontHighlight", "GameTooltip", "GameTooltip_Hide",
    "GetAchievementInfo", "GetActiveTitle", "GetAddOnInfo", "GetAddOnMemoryUsage", "GetAuctionSellItemInfo",
    "GetAvailableTitle", "GetBindLocation", "GetBindingAction", "GetBindingName", "GetBindingText",
    "GetBlockChance", "GetCameraZoom", "GetChannelList", "GetCoinTextureString", "GetCombatRatingBonus",
    "GetContainerItemID", "GetContainerItemInfo", "GetContainerItemLink", "GetContainerNumSlots",
    "GetCritChance", "GetCurrentKeyBoardFocus", "GetCurrentRegion", "GetCursorInfo",
    "GetDetailedItemLevelInfo", "GetDifficultyInfo", "GetDodgeChance", "GetExpertise", "GetHitModifier", "GetSpellHitModifier", "GetFactionInfo", "GetFactionInfoByID",
    "GetGuildBankItemInfo", "GetGuildBankItemLink", "GetGuildBankMoneyTransaction", "GetGuildBankTransaction",
    "GetGuildEventInfo", "GetGuildMemberRecipes", "GetGuildTradeSkillInfo", "GetHaste", "GetInboxHeaderInfo",
    "GetInboxInvoiceInfo", "GetInboxNumItems", "GetInstanceInfo", "GetInventoryItemCount",
    "GetInventoryItemDurability", "GetInventoryItemID", "GetInventoryItemLink", "GetInventoryItemTexture",
    "GetItemCooldown", "GetItemCount", "GetItemIcon", "GetItemInfo", "GetItemInfoInstant", "GetItemSpell",
    "GetItemStats", "GetLootRollItemLink", "GetLootSlotLink", "GetMasteryEffect", "GetMaxPlayerLevel",
    "GetMerchantItemID", "GetMerchantItemInfo", "GetMerchantItemLink", "GetMerchantItemMaxStack",
    "GetMerchantNumItems", "GetMoneyString", "GetNumActiveQuests", "GetNumAvailableQuests",
    "GetNumCompanions", "GetNumFactions", "GetNumGuildBankMoneyTransactions", "GetNumGuildBankTabs",
    "GetNumGuildBankTransactions", "GetNumGuildEvents", "GetNumGuildTradeSkill", "GetNumLootItems",
    "GetNumQuestChoices", "GetNumQuestRewards", "GetNumRoutes", "GetNumSavedInstances",
    "GetNumSubgroupMembers", "GetNumTradeSkills", "GetNumTrainerServices", "GetParryChance",
    "GetPlayerFacing", "GetPlayerInfoByGUID", "GetProfessionInfo", "GetProfessions",
    "GetQuestDifficultyColor", "GetQuestID", "GetQuestItemInfo", "GetQuestItemLink", "GetQuestLogTitle",
    "GetQuestMoneyToGet", "GetQuestReward", "GetRaidRosterInfo", "GetRealZoneText", "GetRepairAllCost",
    "GetRewardMoney", "GetRewardXP", "GetSavedInstanceEncounterInfo", "GetSavedInstanceInfo",
    "GetSkillLineInfo", "GetSpecializationInfo", "GetSpecializationRole", "GetSpellBonusDamage",
    "GetSpellBonusHealing", "GetSpellCooldown", "GetSpellCritChance", "GetSpellInfo", "GetSpellLink",
    "GetSpellTexture", "GetTalentTabInfo", "GetTaxiMapID", "GetText", "GetTrackingTexture",
    "GetTradeSkillInfo", "GetTrainerServiceCost", "GetTrainerServiceInfo", "GetTrainerServiceLevelReq",
    "GetUnitSpeed", "GetVersatilityBonus", "GetWeaponEnchantInfo", "GetXPExhaustion", "GetZoneText",
    "GuildBankFrame", "GuildFrame", "GuildFrameGuildInformationButton", "GuildInfoFrame", "GuildInvite",
    "HandleModifiedItemClick", "HasNewMail", "HideUIPanel", "INVSLOT_AMMO", "ITEM_ACCOUNTBOUND",
    "ITEM_BNETACCOUNTBOUND", "ITEM_QUALITY_COLORS", "ITEM_REQ_REPUTATION", "ITEM_SOULBOUND",
    "InterfaceOptionsFrame", "InterfaceOptionsFrame_OpenToCategory", "InterfaceOptions_AddCategory",
    "InviteUnit", "IsAddOnLoaded", "IsAltKeyDown", "IsControlKeyDown", "IsEquippableItem", "IsFishingLoot",
    "IsGuildLeader", "IsIgnored", "IsIndoors", "IsModifiedClick", "IsMounted", "IsPlayerSpell",
    "IsQuestCompletable", "IsQuestFlaggedCompleted", "IsResting", "IsShiftKeyDown", "IsSpellKnown",
    "IsTradeskillTrainer", "IsUsableSpell", "IsUsingLegacyAuctionClient", "ItemLocation", "ItemRefTooltip",
    "JoinTemporaryChannel", "LFDMicroButton", "LFGBrowseFrame", "LFGParentFrame",
    "LOCALIZED_CLASS_NAMES_MALE", "LOOT_ITEM", "LOOT_ITEM_MULTIPLE", "LOOT_ITEM_PUSHED_SELF",
    "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "LOOT_ITEM_SELF", "LOOT_ITEM_SELF_MULTIPLE", "LeaveChannelByName",
    "LibStub", "LoadAddOn", "MAX_GUILDBANK_TABS", "MAX_PLAYER_LEVEL", "MailFrame", "MailFrameTab2", "Menu",
    "MenuUtil", "MerchantFrame", "Minimap", "MoneyInputFrame_GetCopper", "MoneyInputFrame_SetCopper",
    "MoneyInputFrame_SetOnValueChangedFunc", "NO", "NORMAL_FONT_COLOR", "NUM_BAG_SLOTS", "NUM_BANKBAGSLOTS",
    "NUM_CONTAINER_FRAMES", "NUM_TOTAL_EQUIPPED_BAG_SLOTS", "NumTaxiNodes", "OKAY", "OpenAllBags",
    "PLAYER_DIFFICULTY1", "PLAYER_DIFFICULTY2", "PLAYER_DIFFICULTY6", "PanelTemplates_EnableTab",
    "PanelTemplates_SetNumTabs", "PaperDollItemsFrame", "PickupContainerItem", "PlaceAuctionBid", "PlaySound",
    "PostAuction", "ProfessionsFrame", "QueryGuildBankLog", "QueryGuildEventLog", "QuestFrame",
    "QuestInfoFrame", "QuestInfoRewardsFrame", "RaidNotice_AddMessage", "RaidWarningFrame", "ReloadUI",
    "RepairAllItems", "RequestRaidInfo", "SAVE", "STANDARD_TEXT_FONT", "Screenshot", "ScrollUtil",
    "SelectActiveQuest", "SelectAvailableQuest", "SendChatMessage", "SendMailFrame", "SendMailNameEditBox",
    "SetAuctionsTabShowing", "SetCVar", "SetGuildRosterShowOffline", "SetItemRef", "SetOverrideBinding",
    "SetOverrideBindingClick", "SetRaidSubgroup", "Settings", "SettingsPanel", "StaticPopup_FindVisible",
    "StaticPopup_Hide", "StaticPopup_Show", "SwapRaidSubgroup", "TOKEN_FILTER_LABEL", "TakeTaxiNode",
    "TaxiGetNodeSlot", "TaxiNodeGetType", "TaxiNodeName", "TaxiNodeOnButtonEnter", "ToggleAllBags",
    "ToggleBag", "ToggleGuildFrame", "ToggleWorldMap", "TomTom", "TooltipDataProcessor", "TradeSkillFrame",
    "UIErrorsFrame", "UIParent", "UNKNOWN", "UNKNOWNOBJECT", "UiMapPoint", "UnitArmor", "UnitAttackPower",
    "UnitAttackSpeed", "UnitBuff", "UnitChannelInfo", "UnitClassification", "UnitDamage", "UnitHealthMax",
    "UnitInParty", "UnitInRaid", "UnitIsAFK", "UnitIsDead", "UnitIsDeadOrGhost", "UnitIsGroupAssistant",
    "UnitIsFriend", "UnitIsGroupLeader", "UnitIsPlayer", "UnitOnTaxi", "UnitSex", "UnitStat", "UnitXP", "UnitXPMax",
    "UpdateAddOnMemoryUsage", "UseContainerItem", "WOW_PROJECT_CAMELOT", "WOW_PROJECT_CLASSIC",
    "WOW_PROJECT_ID", "WOW_PROJECT_MAINLINE", "WorldFrame", "WorldMapFrame", "YES", "debugprofilestop",
    "issecretvalue",
    -- Eigene Schriften (CreateFont) und benannte Fenster, die per Name gelesen werden
    "GPFont_Text", "GPFont_TextSmall", "GPFont_Normal", "GPFont_Large", "GPFont_Huge", "GPFont_Chat",
    "GPFont_Button", "GPFont_ButtonOff", "GPFont_ButtonActive",
    "GPRaresTarget", "GuildPrideFrame", "GuildPridePollDialog", "GuildPrideIntroFrame",
    "GuildPrideCreateEvent",
    "Auctionator", "TomTom", "LibStub", "BugGrabber",
}

-- Tests und Entwicklungswerkzeuge bauen die WoW-Umgebung nach und setzen beliebige Globale
files["tests/**"] = { ignore = { "1.." } }

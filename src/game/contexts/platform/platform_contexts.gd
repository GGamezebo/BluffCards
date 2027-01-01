class_name PlatformContexts
extends RefCounted

## Names of the platform contexts in `app_hfsm.json` → scripts. A new platform = its state there, a line here,
## a preset with its feature and a target in `tools/build_targets.ps1`.


static func all() -> Dictionary:
	return {
		"PlatformRouterContext": PlatformRouterContext,
		"WebContext": WebContext,
		"SiteContext": SiteContext,
		"ItchContext": ItchContext,
		"YandexGamesContext": YandexGamesContext,
		"VkContext": VkContext,
		"TelegramContext": TelegramContext,
		"MobileContext": MobileContext,
		"AndroidContext": AndroidContext,
		"GooglePlayContext": GooglePlayContext,
		"RuStoreContext": RuStoreContext,
		"IosContext": IosContext,
		"DesktopContext": DesktopContext,
		"SteamContext": SteamContext,
	}

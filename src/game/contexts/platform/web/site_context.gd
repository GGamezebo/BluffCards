class_name SiteContext
extends PlatformContext

## Own site (bluffcards.duckdns.org): no store around the game.


func _enter() -> void:
	set_store("site")

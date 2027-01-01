class_name IosContext
extends PlatformContext

## iOS: Sign in with Apple, StoreKit and APNs come here.


func _enter() -> void:
	set_platform("ios", "app_store")

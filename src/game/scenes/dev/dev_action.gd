@tool
class_name DevAction
extends Button

## One command of `DevDialog`: what the server's RPC bc_dev gets (server/ts/src/dev.ts). A new command = a new
## button in the scene.

@export var op: String = ""
@export var value: int = 0

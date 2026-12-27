class_name ContractSet
extends Resource

## Looks of all goals by kind. A kind this client does not know yet gets `unknown`: it still counts and pays.

@export var looks: Array[ContractLook] = []
@export var unknown: ContractLook


func of(kind: String) -> ContractLook:
	for look in looks:
		if look.kind == kind:
			return look
	return unknown

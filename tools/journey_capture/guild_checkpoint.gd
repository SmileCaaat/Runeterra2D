extends "res://tests/verify_company_career.gd"

## Produce a new checkpoint from the tested mail route and a final approach
## to the fortress. Never open the player's save or import resident identities.
func _run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1 or not args[0].is_absolute_path() or args[0].contains("://"):
		push_error("Supply an unused absolute filesystem prefix for the tour.")
		quit(1)
		return
	var store:=CampaignStore.new(args[0])
	if store.exists():
		push_error("The checkpoint already exists. Choose a fresh prefix.")
		quit(1)
		return
	_first_route()
	if errors.is_empty():
		_visit("halls")
		_rest()
		_order("vocation",C.PATROL)
	if not errors.is_empty():
		quit(1)
		return
	var visit:={"leader":"garen","seals":0,"range":58.0,"politics":false,"ocean":false}
	if not store.write(w,{},visit) or store.read().is_empty():
		push_error("Cannot prepare the tour: "+store.reason)
		quit(1)
		return
	print("GUILD_CHECKPOINT members=",R.headcount(p)," at=",p.at," gold=",p.gold," fame=",p.fame," tick=",w.tick)
	quit()

extends SceneTree

## Exercise repeated long-distance replanning on a disposable loopback server.
## Acknowledgement is observed on both the public marker and private itinerary.
## The measured round trip includes polling and the 5 Hz publication interval.
const PLAYERS := 30
const ROUNDS := 36
const INTERVAL_MS := 4000
const TIMEOUT_MS := 7000
var sessions: Array[CampaignSession] = []
var targets: Array[String] = []
var sent: Array[int] = []
var ack_ms: Array[int] = []
var peak_rows := 0
var slowest_burst := 0
var distance: Array[float] = []
var last: Array[Vector2] = []


func _initialize() -> void:
	call_deferred("_drive")


func _drive() -> void:
	Engine.max_fps = 60
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].is_valid_int():
		_finish("Use -- PORT on a fresh local test server")
		return
	for i in PLAYERS:
		var view := OverlandWorld.new()
		var peer := CampaignSession.new()
		if not view.start(false) or not peer.open(view, "127.0.0.1:" + args[0], false, Crypto.new().generate_random_bytes(32)):
			_finish("Cannot create a visitor. " + peer.error)
			return
		sessions.append(peer)
		targets.append("")
		sent.append(0)
		distance.append(0.0)
		last.append(Vector2.ZERO)
	var until := Time.get_ticks_msec() + TIMEOUT_MS
	while not sessions.all(func(s: CampaignSession) -> bool: return s.ready and s.world.parties.size() >= PLAYERS + 28):
		await process_frame
		if not _poll():
			return
		if Time.get_ticks_msec() >= until:
			_finish("Incomplete roster")
			return
	var map := sessions[0].world
	if map.tick >= 900 or sessions[0].resting != 0:
		_finish("This probe requires a new test world")
		return
	for i in PLAYERS:
		last[i] = sessions[i].world.parties[sessions[i].local_id].pos
	var sites := map.sites.keys()
	var start := Time.get_ticks_msec()
	var first_tick := map.tick
	var count := 0
	var next := start
	var burst := false
	print("TRAFFIC_START players=", PLAYERS, " tick=", first_tick)
	while true:
		await process_frame
		if not _poll():
			return
		var now := Time.get_ticks_msec()
		var waiting := false
		for i in PLAYERS:
			var s := sessions[i]
			var p: Dictionary = s.world.parties[s.local_id]
			distance[i] += last[i].distance_to(p.pos)
			last[i] = p.pos
			if targets[i].is_empty():
				continue
			if p.at == targets[i] or (p.target == targets[i] and p.goal == map.sites[targets[i]].pos):
				var delay := now - sent[i]
				if burst:
					slowest_burst = maxi(slowest_burst, delay)
				else:
					ack_ms.append(delay)
				targets[i] = ""
			elif now - sent[i] >= TIMEOUT_MS:
				_finish("No matching response for visitor %d, destination %s" % [i, targets[i]])
				return
			else:
				waiting = true
		if count < PLAYERS * ROUNDS and now >= next:
			var index := count % PLAYERS
			if not targets[index].is_empty() or not _order(index, count / PLAYERS, sites, now):
				_finish("Previous route unconfirmed or command not submitted")
				return
			count += 1
			next = start + count * INTERVAL_MS / PLAYERS
		elif count == PLAYERS * ROUNDS and not waiting:
			if burst:
				break
			burst = true
			for i in PLAYERS:
				if not _order(i, ROUNDS, sites, now):
					_finish("Unable to submit final group order")
					return
	peak_rows = maxi(peak_rows, map.parties.size())
	ack_ms.sort()
	var min_distance: float = distance.min()
	if min_distance < 40.0 or ack_ms.size() != PLAYERS * ROUNDS:
		_finish("Travel or acknowledgement count is incomplete")
		return
	print("TRAFFIC_OK players=", PLAYERS, " orders=", ack_ms.size(), " confirmed=", ack_ms.size(),
		" elapsed_ms=", Time.get_ticks_msec() - start, " steps=", map.tick - first_tick,
		" peak_rows=", peak_rows, " min_distance=", min_distance,
		" p50_ms=", _percentile(0.5), " p95_ms=", _percentile(0.95), " max_ms=", ack_ms[-1],
		" burst=", PLAYERS, " burst_max_ms=", slowest_burst)
	_finish()


## Choose a different destination even when a short trip has just finished.
func _order(i: int, seq: int, sites: Array, now: int) -> bool:
	var peer := sessions[i]
	var p: Dictionary = peer.world.parties[peer.local_id]
	var n := (11 * i + 17 * seq + 41) % sites.size()
	while sites[n] in [p.at, p.target]:
		n = (n + 1) % sites.size()
	targets[i] = sites[n]
	sent[i] = now
	return peer.order("move", Vector2.ZERO, targets[i])


func _percentile(ratio: float) -> int:
	return ack_ms[ceili(ack_ms.size() * ratio) - 1]


func _poll() -> bool:
	for peer: CampaignSession in sessions:
		peer.poll()
		if not peer.error.is_empty():
			_finish(peer.error)
			return false
	peak_rows = maxi(peak_rows, sessions[0].world.parties.size())
	return true


func _finish(problem := "") -> void:
	for peer: CampaignSession in sessions:
		peer.close()
	if problem != "":
		push_error(problem)
	quit(0 if problem == "" else 1)

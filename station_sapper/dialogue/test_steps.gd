extends RefCounted

# Helpers for gameplay tests that begin after the briefing. Exercise actual
# choices and puzzle events instead of granting story flags.
static func through(m,id,branch=0):
	for step in 90:
		if m.current.get("id")!=id:return m.finished.has(id)
		if m.current.get("auto",false):
			m.current.time=m.current.delay
			m.current.erase("auto")
		m.advance(branch if m.current.options else -1)
	return false

static func start(game,branch=0):
	var m=game.dialogue
	if not through(m,"van",branch):return false
	m.quiet=0.
	m.context(.6)
	if m.current.get("id")!="call":return false
	m.toggle()
	m.puzzle.tune(0,.5)
	m.puzzle.tune(1,.85)
	m.puzzle.tune(2,.27)
	m.confirm()
	return through(m,"call",branch) and m.events.has("mission_received")

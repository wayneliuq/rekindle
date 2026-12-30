import re,os
os.chdir('/tmp/g3/game')
p='play/art.gd'; t=open(p).read()
i=t.index('static func tex('); j=t.index('\n\n',i)
t=t[:i]+'''static func tex(file: String) -> Texture2D:
	if not _kept.has(file):
		var im := Image.load_from_file(ROOT + (file if FileAccess.file_exists(ROOT + file) else "realm1/" + file))
		if im: im.generate_mipmaps()
		_kept[file] = PlaceholderTexture2D.new()
		if im: _kept[file] = ImageTexture.create_from_image(im)
	return _kept[file]'''+t[j:]
open(p,'w').write(t)
p='project.godot'; t=open(p).read(); t=re.sub(r'viewport_width=.*','viewport_width=1200',t); t=re.sub(r'viewport_height=.*','viewport_height=920',t); t=re.sub(r'window/stretch.*\n','',t); open(p,'w').write(t)
f=open('/tmp/g2/game/film.gd').read()
b=f.index('func _initialize'); c=f.index('	if mode == "cards":'); d=f.index('	set_meta("on", true)'); e=f.index('func label(')
head='extends SceneTree\n## film-all.gd : every card with two layers, turned in the hand, from the real game code\nvar t := 0.0\nvar pairs := []\nvar hold: Control\nvar s := {}\nconst LEN := 4.0\n\n'
f=head+f[b:c].replace('	mode = OS.get_cmdline_user_args()[0]\n','')+'''	for n in Depth.CARDS:
		var c := CardTurn.new(CardFace.whole(s, n, J.s(Cards.CARD[n].cost), 540.0, Callable()), Art.frame(Cards.look(n)), Color.WHITE)
		c.yaw = 0.0
		c.scale = Vector2(0.5, 0.5)
		c.position = Vector2(150 + 300 * (pairs.size() % 4), 240 + 440 * int(pairs.size() / 4.0))
		pairs.append(c)
		hold.add_child(c)
'''+f[d:e]+'''func _process(dt: float) -> bool:
	if not has_meta("on"): return false
	t += dt
	if t > LEN: return true
	var lean := Vector2(sin(t / LEN * TAU), sin(t / LEN * PI) * 0.6)
	Foil.hand = lean * 0.7
	Foil.tick(dt)
	for c in pairs:
		c.yaw = -lean.x * 0.42
		c.pitch = lean.y * 0.22
	return false

'''+f[f.index('func siege('):]
open('film.gd','w').write(f)

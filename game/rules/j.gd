class_name J
## Helpers the rules lean on where GDScript's own behaviour differs from the web game's:
## missing values, number keys, stable sorting, rounding, text formatting.

const DATA_DIR := "res://data/"
const SAVE_DIR := "user://"
static var _data := {}
static var _rx := {}
static var _next_id := 1


## Fills every table of the rules, in the order they depend on each other. Call once at start.
static func boot() -> void:
	for m in [Num, RealmMap, Cards, Ledger, Unlocks, Effects, Fusion, Meta, Deeds, Missions, Spoils, Dynasty, Siege, RankText, Fire, Evo]:
		m.boot()


## The same list with every entry only once.
static func once(list: Array) -> Array:
	var out := []
	for x in list:
		if not out.has(x): out.append(x)
	return out


# ---------- missing values and truth ----------
static func t(v: Variant) -> bool:
	match typeof(v):
		TYPE_NIL: return false
		TYPE_BOOL: return v
		TYPE_INT: return v != 0
		TYPE_FLOAT: return v != 0.0 and not is_nan(v)
		TYPE_STRING: return v != ""
	return true


static func nn(a: Variant, b: Variant) -> Variant:
	return a if a != null else b


static func nnf(a: Variant, b: Callable) -> Variant:
	return a if a != null else b.call()


static func orr(a: Variant, b: Variant) -> Variant:
	return a if t(a) else b


static func orf(a: Variant, b: Callable) -> Variant:
	return a if t(a) else b.call()


## Same kind and same value (a whole number equals its decimal twin).
static func eq(a: Variant, b: Variant) -> bool:
	var x := typeof(a)
	var y := typeof(b)
	if x == TYPE_INT: x = TYPE_FLOAT
	if y == TYPE_INT: y = TYPE_FLOAT
	if x != y: return false
	return is_same(a, b) if x == TYPE_DICTIONARY or x == TYPE_ARRAY else a == b


static func is_type(v: Variant, type: String) -> bool:
	match type:
		"number": return v is float or v is int
		"string": return v is String
		"boolean": return v is bool
		"undefined": return v == null
		"function": return v is Callable
	return v is Dictionary or v is Array


static func call_if(f: Variant, args: Array) -> Variant:
	return f.callv(args) if f != null else null


# ---------- reading and writing dictionaries and arrays ----------
static func g(o: Variant, key: Variant) -> Variant:
	if o == null: return null
	if o is Dictionary: return o.get(key)
	return at(o, float(key))


## Item i, or null when there is none.
static func at(o: Variant, i: float) -> Variant:
	if o == null or i < 0.0 or i >= (o.length() if o is String else o.size()): return null
	return o[int(i)]


static func at_neg(o: Array, i: float) -> Variant:
	return at(o, i + o.size() if i < 0.0 else i)


static func size(o: Variant) -> Variant:
	if o == null: return null
	return o.length() if o is String else o.size()


static func setx(o: Variant, key: Variant, v: Variant) -> Variant:
	o[key] = v
	return v


## Reads o[key], filling it with v first when it is missing.
static func dflt(o: Dictionary, key: Variant, v: Variant) -> Variant:
	if o.get(key) == null: o[key] = v
	return o[key]


## Adds, then returns the new value.
static func pre(o: Dictionary, key: String, by: float) -> float:
	o[key] += by
	return o[key]


## Adds, but returns the value from before.
static func post(o: Dictionary, key: String, by: float) -> float:
	var v: float = o[key]
	o[key] = v + by
	return v


static func put(o: Dictionary, key: Variant, v: Variant) -> Dictionary:
	o[key] = v
	return o


## A number as a dictionary key ("3").
static func k(v: Variant) -> String:
	return v if v is String else s(v)


## Something small that names this exact dictionary or array, to key a table by.
static func oid(o: Variant) -> Variant:
	if o is Dictionary:
		if o.has("id"): return o.id
		if not o.has("_oid"):
			o["_oid"] = _next_id
			_next_id += 1
		return o["_oid"]
	return hash(o)


## Keys in the web game's order: whole numbers first and ascending, then the rest as added.
static func keys(o: Variant) -> Array:
	if o == null: return []
	var ks: Array = o.keys()
	var nums: Array = []
	for x in ks:
		if x is String and x.length() < 10 and x.is_valid_int() and str(int(x)) == x and x[0] != "-": nums.append(x)
	if nums.is_empty(): return ks
	nums.sort_custom(func(a, b): return int(a) < int(b))
	var had := {}
	for x in nums: had[x] = true
	for x in ks: if not had.has(x): nums.append(x)
	return nums


static func vals(o: Variant) -> Array:
	return keys(o).map(func(x): return o[x])


static func entries(o: Variant) -> Array:
	return keys(o).map(func(x): return [x, o[x]])


static func from_entries(list: Array) -> Dictionary:
	var o := {}
	for e in list: o[float(e[0]) if e[0] is int else e[0]] = e[1]
	return o


static func set_of(list: Array) -> Dictionary:
	var o := {}
	for x in list: o[float(x) if x is int else oid(x) if x is Dictionary or x is Array else x] = true
	return o


## Later dictionaries win; missing ones are skipped.
static func mix(list: Array) -> Dictionary:
	var o := {}
	for d in list: if d is Dictionary: o.merge(d, true)
	return o


# ---------- arrays ----------
static func arr(a: Variant) -> Array:
	return a if a != null else []


static func copy(a: Variant) -> Array:
	return a.duplicate() if a != null else []


static func cat(list: Array) -> Array:
	var o: Array = []
	for a in list: if a != null: o.append_array(a)
	return o


static func blank(n: float) -> Array:
	var o: Array = []
	o.resize(int(n))
	return o


static func fill(a: Array, v: Variant) -> Array:
	a.fill(v)
	return a


static func resize(a: Array, n: float) -> void:
	a.resize(int(n))


static func has(a: Array, v: Variant) -> bool:
	return index(a, v) >= 0.0


static func index(a: Array, v: Variant) -> float:
	for i in a.size(): if eq(a[i], v): return float(i)
	return -1.0


static func find(a: Array, f: Callable) -> Variant:
	for x in a: if f.call(x): return x
	return null


static func findi(a: Array, f: Callable) -> Variant:
	for i in a.size(): if f.call(a[i], float(i)): return a[i]
	return null


static func find_ix(a: Array, f: Callable) -> float:
	for i in a.size(): if f.call(a[i]): return float(i)
	return -1.0


static func find_ixi(a: Array, f: Callable) -> float:
	for i in a.size(): if f.call(a[i], float(i)): return float(i)
	return -1.0


static func filteri(a: Array, f: Callable) -> Array:
	var o: Array = []
	for i in a.size(): if f.call(a[i], float(i)): o.append(a[i])
	return o


static func mapi(a: Array, f: Callable) -> Array:
	var o: Array = []
	for i in a.size(): o.append(f.call(a[i], float(i)))
	return o


static func anyi(a: Array, f: Callable) -> bool:
	return find_ixi(a, f) >= 0.0


static func alli(a: Array, f: Callable) -> bool:
	for i in a.size(): if not f.call(a[i], float(i)): return false
	return true


static func truthy(a: Array) -> Array:
	return a.filter(func(x): return t(x))


static func flat(a: Array) -> Array:
	var o: Array = []
	for x in a:
		if x is Array: o.append_array(x)
		else: o.append(x)
	return o


static func reduce(a: Array, start: Variant, f: Callable) -> Variant:
	var v: Variant = start
	for x in a: v = f.call(v, x)
	return v


static func reducei(a: Array, start: Variant, f: Callable) -> Variant:
	var v: Variant = start
	for i in a.size(): v = f.call(v, a[i], float(i))
	return v


## Sorts in place and keeps equal items in their order (Godot's own sort does not). f gives below 0 when a goes first.
## Short lists take the same steps as the web game's sort, because a few rules compare cards that have no plain cost and
## then the steps decide the winner.
static func sort(a: Array, f: Callable) -> Array:
	var n := a.size()
	if n < 2: return a
	if n >= 64:
		var mid := n >> 1
		var l := sort(a.slice(0, mid), f)
		var r := sort(a.slice(mid), f)
		var i := 0
		var j := 0
		for to in n:
			if j >= r.size() or i < l.size() and not (f.call(r[j], l[i]) < 0.0):
				a[to] = l[i]
				i += 1
			else:
				a[to] = r[j]
				j += 1
		return a
	# the part that is already in order (or exactly reversed) stays; the rest is slotted in one by one
	var falling: bool = f.call(a[1], a[0]) < 0.0
	var run := 2
	while run < n and (f.call(a[run], a[run - 1]) < 0.0) == falling: run += 1
	if falling:
		var head := a.slice(0, run)
		for i in run: a[i] = head[run - 1 - i]
	for at_ in range(run, n):
		var x: Variant = a[at_]
		var lo := 0
		var hi := at_
		while lo < hi:
			var m := (lo + hi) >> 1
			if f.call(x, a[m]) < 0.0: hi = m
			else: lo = m + 1
		for i in range(at_, lo, -1): a[i] = a[i - 1]
		a[lo] = x
	return a


static func sort_plain(a: Array) -> Array:
	return sort(a, func(x, y): return -1.0 if s(x) < s(y) else 1.0 if s(x) > s(y) else 0.0)


static func _bound(i: float, n: int) -> int:
	return maxi(0, n + int(i)) if i < 0.0 else int(minf(i, n))


static func slice(a: Array, from: float = 0.0, to: float = INF) -> Array:
	return a.slice(_bound(from, a.size()), _bound(to, a.size())) if _bound(from, a.size()) < _bound(to, a.size()) else []


## Takes `count` items out at `from`, puts `add` there, and returns what came out.
static func splice(a: Array, from: float, count: float, add: Array) -> Array:
	var b := _bound(from, a.size())
	var c := clampi(int(minf(count, a.size())), 0, a.size() - b)
	var out := a.slice(b, b + c) if c > 0 else []
	for _i in c: a.remove_at(b)
	for i in add.size(): a.insert(b + i, add[i])
	return out


static func unshift(a: Array, add: Array) -> void:
	for i in add.size(): a.insert(i, add[i])


static func reversed_in_place(a: Array) -> Array:
	a.reverse()
	return a


static func join(a: Array, sep: String) -> String:
	return sep.join(PackedStringArray(a.map(func(x): return s(x) if x != null else "")))


# ---------- numbers ----------
static func num(v: Variant) -> float:
	if v == null: return NAN
	if v is bool: return 1.0 if v else 0.0
	if v is String:
		var x: String = v.strip_edges()
		return 0.0 if x == "" else x.to_float() if x.is_valid_float() else NAN
	return float(v)


static func is_int(v: Variant) -> bool:
	return v is int or v is float and is_finite(v) and v == floorf(v)


## Rounds halves up, also below zero (-2.5 gives -2).
static func rnd(x: float) -> float:
	var f := floorf(x)
	return f + 1.0 if x - f >= 0.5 else f


static func pw(a: float, b: float) -> float:
	return pow(a, b)


## Length of (x, y), summed the way the web game's browser does it, so results match to the last digit.
static func hypot(x: float, y: float) -> float:
	x = absf(x)
	y = absf(y)
	var m := maxf(x, y)
	if m == 0.0: return 0.0
	var sum := 0.0
	var fix := 0.0
	for v: float in [x, y]:
		var n := v / m
		var q := n * n - fix
		var p := sum + q
		fix = (p - sum) - q
		sum = p
	return sqrt(sum) * m


static func maxa(a: Array) -> float:
	var m := -INF
	for x in a: m = maxf(m, x)
	return m


static func mina(a: Array) -> float:
	var m := INF
	for x in a: m = minf(m, x)
	return m


static func xor(a: float, b: float) -> float:
	var v := (int(a) ^ int(b)) & 0xffffffff
	return float(v - 0x100000000 if v >= 0x80000000 else v)


static func u32(x: float) -> float:
	return float(int(x) & 0xffffffff)


static func now() -> float:
	return floorf(Time.get_unix_time_from_system() * 1000.0)


## The date where the player is, for the daily offer ("2026-12-22", no leading zeros).
static func day(ms: float) -> String:
	var bias: float = Time.get_time_zone_from_system().bias * 60.0
	var d := Time.get_date_dict_from_unix_time(int(ms / 1000.0 + bias))
	return "%d-%d-%d" % [d.year, d.month, d.day]


# ---------- text ----------
static func s(v: Variant) -> String:
	if v is String: return v
	if v is int: return str(v)
	if v is float:
		if v == floorf(v) and absf(v) < 1e15: return str(int(v))
		for p in range(1, 18):
			var x := String.num(v, p)
			if x.to_float() == v: return x
		return String.num(v, 17)
	if v == null: return "undefined"
	return str(v)


static func s0(v: Variant) -> String:
	return s(v) if v != null else ""


static func fixed(v: float, digits: float) -> String:
	return ("%." + str(int(digits)) + "f") % v


## 12,345.6
static func loc(v: float) -> String:
	var x := absf(rnd(v * 1000.0) / 1000.0)
	var whole := str(int(x))
	var out := ""
	while whole.length() > 3:
		out = "," + whole.right(3) + out
		whole = whole.left(-3)
	var rest := fixed(x - floorf(x), 3).substr(1).rstrip("0").rstrip(".")
	return ("-" if v < 0.0 and x > 0.0 else "") + whole + out + rest


static func split(text: String, sep: String) -> Array:
	return Array(text.split(sep))


static func sslice(text: String, from: float, to: float = INF) -> String:
	var a := _bound(from, text.length())
	var b := _bound(to, text.length())
	return text.substr(a, b - a) if b > a else ""


static func pad(text: String, n: float, with := " ") -> String:
	return text.lpad(int(n), with)


static func cmp(a: String, b: String) -> float:
	var c := a.nocasecmp_to(b)
	return float(c if c != 0 else b.casecmp_to(a))


static func replace1(text: String, what: String, with: Variant) -> String:
	var i := text.find(what)
	if i < 0: return text
	return text.left(i) + (with.call() if with is Callable else with) + text.substr(i + what.length())


static func _regex(pattern: String, icase := false) -> RegEx:
	var p := ("(?i)" if icase else "") + pattern
	if not _rx.has(p): _rx[p] = RegEx.create_from_string(p)
	return _rx[p]


static func rx_replace(text: String, pattern: String, with: Variant, all: bool, icase := false) -> String:
	var rx := _regex(pattern, icase)
	if not (with is Callable): return rx.sub(text, with, all)
	var out := ""
	var from := 0
	for m in rx.search_all(text):
		out += text.substr(from, m.get_start() - from) + with.call(m.get_string())
		from = m.get_end()
		if not all: break
	return out + text.substr(from)


## The match and its groups by number ("0", "1"), or null.
static func rx_match(text: String, pattern: String) -> Variant:
	var m := _regex(pattern).search(text)
	if m == null: return null
	var o := {}
	for i in m.strings.size(): o[str(i)] = m.strings[i]
	return o


# ---------- files ----------
static func data(file: String) -> Variant:
	if not _data.has(file): _data[file] = JSON.parse_string(FileAccess.get_file_as_string(DATA_DIR + file))
	return _data[file]


static func json(v: Variant) -> String:
	return JSON.stringify(v, "", false, true)


## Null when the text is not valid JSON.
static func parse(text: String) -> Variant:
	var p := JSON.new()
	return p.data if p.parse(text) == OK else null


static func _path(key: String) -> String:
	return SAVE_DIR + key.validate_filename() + ".json"


## The saved text; the save before it when the newest is missing or damaged; null when there is neither.
static func load_text(key: String) -> Variant:
	for path in [_path(key), _path(key) + ".bak"]:
		if not FileAccess.file_exists(path): continue
		var text := FileAccess.get_file_as_string(path)
		if parse(text) is Dictionary: return text
	return null


static func save_text(key: String, text: String) -> void:
	var path := _path(key)
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null: return
	f.store_string(text)
	f.flush()
	var ok := f.get_error() == OK
	f.close()
	if not ok: return  # a full disk keeps the last good save
	if FileAccess.file_exists(path): DirAccess.rename_absolute(path, path + ".bak")
	DirAccess.rename_absolute(path + ".tmp", path)  # a crash while writing never leaves half a save


static func erase_text(key: String) -> void:
	for end in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_path(key) + end): DirAccess.remove_absolute(_path(key) + end)

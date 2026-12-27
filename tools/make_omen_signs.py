"""Draws the 12 Omen emblems, one svg each. The game has them as png of 144 by 144 in game/art/realm1/icons, omen-<name>.png: this doesn't
make those, so open the svg in any drawing program and export it at that size.

    python3 tools/make_omen_signs.py <folder for the svg>"""
import math, sys
C, G = "#f3e6c8", "#e9b44c"
def tower(x, y, k=1.0, c=C):
    pts = [(-9,16),(-7,0),(-11,-4),(-11,-14),(-5,-14),(-5,-9),(-2.5,-9),(-2.5,-14),(2.5,-14),(2.5,-9),(5,-9),(5,-14),(11,-14),(11,-4),(7,0),(9,16)]
    return f'<path d="M{" L".join(f"{x+a*k:.1f},{y+b*k:.1f}" for a,b in pts)} Z" fill="{c}" stroke="none"/>'
def gem(x, y, r, c): return f'<path d="M{x},{y-r} L{x+r},{y} L{x},{y+r} L{x-r},{y} Z" fill="{c}" stroke="none"/>'
def man(x, y, k, c): return f'<circle cx="{x}" cy="{y-13*k}" r="{5.5*k}" fill="{c}" stroke="none"/><path d="M{x-8*k},{y+10*k} V{y-1*k} Q{x-8*k},{y-6*k} {x-3*k},{y-6*k} H{x+3*k} Q{x+8*k},{y-6*k} {x+8*k},{y-1*k} V{y+10*k} Z" fill="{c}" stroke="none"/>'
def star(x, y, r, c, q=.45, n=5): return '<path d="M' + " L".join(f"{x+math.sin(i*math.pi/n)*(r if i%2==0 else r*q):.1f},{y-math.cos(i*math.pi/n)*(r if i%2==0 else r*q):.1f}" for i in range(2*n)) + f' Z" fill="{c}" stroke="none"/>'
def card(x, y, a, c, edge="none"): return f'<rect x="{x-9}" y="{y-13}" width="18" height="26" rx="3" transform="rotate({a} {x} {y})" fill="{c}" stroke="{edge}" stroke-width="2.5"/>'
def foot(x, y, a, c): return f'<g transform="translate({x} {y}) rotate({a})" fill="{c}" stroke="none"><ellipse cx="0" cy="-4" rx="6" ry="9"/><ellipse cx="0" cy="11" rx="4.5" ry="5.5"/></g>'
S = {
 "payday": gem(32,16,12,G)+gem(18,40,12,C)+gem(46,40,12,C),
 "helping": man(32,42,1.05,C)+f'<path d="M12,42 A22,22 0 1 1 52,42" stroke="{G}"/><path d="M45,37 L52,44 L59,36" stroke="{G}"/>',
 "chairs": tower(16,36)+tower(48,36)+f'<path d="M14,14 Q32,2 50,14 M43,14.5 L50.5,14.5 L50.5,7" stroke="{G}"/><path d="M50,57 Q32,66 14,57 M21,57 L13.5,56.5 L13.5,63" stroke="{G}"/>',
 "slate": card(22,36,-16,"#8a7f69")+card(40,32,10,C)+f'<path d="M40,24 V40 M32,32 H48" stroke="{G}" stroke-width="4" transform="rotate(10 40 32)"/>',
 "giants": man(22,42,1.7,C)+man(45,51,.62,G)+man(56,51,.62,G)+man(50.5,35,.62,G),
 "toy": tower(28,42,1.25)+star(49,17,13,G,.35,4),
 "sneak": f'<path d="M14,40 V22 L22,29 L32,14 L42,29 L50,22 V40 Z" fill="{G}" stroke="none"/><circle cx="25" cy="34" r="3.2" fill="#14202e" stroke="none"/><circle cx="39" cy="34" r="3.2" fill="#14202e" stroke="none"/><path d="M6,42 H58 M6,52 H20 M28,52 H58" stroke="{C}"/>',
 "feet": foot(40,20,-80,C)+foot(46,42,-100,C)+f'<path d="M24,31 H6 M13,23 L5,31 L13,39" stroke="{G}"/>',
 "variety": f'<circle cx="17" cy="43" r="10" fill="{C}" stroke="none"/><rect x="37" y="33" width="20" height="20" rx="3" fill="{C}" stroke="none"/><path d="M32,7 L43,26 H21 Z" fill="{G}" stroke="none"/>',
 "twins": tower(19,34,1.25)+tower(45,34,1.25,G),
 "smith": f'<g transform="rotate(38 32 32)"><rect x="28.5" y="22" width="7" height="36" rx="3" fill="{C}" stroke="none"/><rect x="16" y="8" width="32" height="16" rx="4" fill="{C}" stroke="none"/></g><path d="M7,36 L14,40 M8,52 L16,49 M22,60 L23,52" stroke="{G}"/>',
 "star": star(32,31,29,G,.55)+man(32,37,.95,"#14202e"),
}
if __name__ == "__main__":
    for k, v in S.items(): open(f"{sys.argv[1]}/{k}.svg","w").write(f'<svg xmlns="http://www.w3.org/2000/svg" width="192" height="192" viewBox="0 0 64 64"><g fill="none" stroke-width="4" stroke-linecap="round" stroke-linejoin="round">{v}</g></svg>')

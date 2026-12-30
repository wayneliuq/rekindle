# One line per card: what the picture must say at a glance (f), and simpler scenes for the busy ones. Writes page/cards.js.
import re
F='''The Drowned King|a dead king is dragging the whole sea with him
The Second Sun|a sun is barely held by its chains
The World Root|one glowing heart feeds everything that grows
The Warwolf|the biggest siege engine of all, and it swallowed the others
Grand Muster|everyone you ever called has come back to fight at once
Abyssal Harpoon|the harpoon has just hooked something far too big
Moonwheel|this wheel turns the tide
Caldera|the road has become a volcano
Linchpin|one golden pin works every trap there is
The Old Barrow|whatever is in there takes everyone who comes close
Mother Oak|one tree shelters and strengthens all the rest
Crown Gear|the crown is the part that rules the machine
The Great Fountain|a fountain strikes like a whip
Monsoon|a whole sky of storm is about to fall
Drowned Bastion|the drowned garrison still holds the gate
Sun Colossus|a burning giant gets hotter with every blow
Glass Obelisk|all the power there is, trapped in one needle of glass
Inferno|nothing survives this wall of fire
Sun Altar|a stolen sun, still burning
Rootwork Mortar|the forest is firing the gun
Motherlode|the deeper it drills, the stronger it gets
White Silence|a whole army stopped by cold in mid-step
Open Shaft|whoever falls in here falls for ever
Strongroom|cold hoarded like gold
Still Water|perfect calm that holds a whole storm
First Spark|one tiny flame changes everything
First Green|life begins again, here
Riverheart|this stone heart beats with a river
Coalheart|this coal is alive and too hot to hold
Heartwood|the heart of the tree is still growing
High Tide Shrine|the sea stands still to worship here
The Undying Forge|this fire works without anyone
The Elder Grove|an old power lives in this ring of trees
Leviathan Ballista|the only crossbow big enough for that
Breaker|the wave is higher than you can run
Royal Banner|she will not let the banner fall
Sun Crystal|someone is running away with a piece of the sun
Phoenix Rite|fire rises out of the grave
Elder Hedge|the hedge is a giant, and it won’t let you pass
Graft|living wood takes hold of dead iron
Ripe Reckoning|the reapers have come for soldiers, not wheat
Fallow Field|rest now, and far more grows back
Seed Vault|what was lost is growing again
High Water|the sea is taking the village, and its light still burns
Glasshouse|the heat is melting the glass
Burn Line|step over this line and you burn
Harvest Moon|the moon itself is the harvest
Clockwork Relay|the machine says everything again
Ice Lens|the lens finds and freezes its target
Company Store|you pay with more than money here
Undermine|the ground drops away under an army
Long Fuse|it is only a matter of time
Long Echo|the sound goes on hitting long after the bell
Full Circle|the bell always comes round again
Paid in Full|this signature costs blood
Last Supper|one servant faces the end with perfect manners
Stopped Clock|time has stopped, even for the rain
Master Movement|the last small part brings the great machine to life
Jewelled Bearing|a whole tower turns on one tiny ruby
Keystone|this one stone holds everything up
Contraband|something precious is hidden under the turnips
Fire Sale|the looters are burning with their loot
Tonic of Three|three powers that hate each other in one flask
Sleeping Draught|a whole army has fallen asleep on the march
Murmuration|the flock is one huge claw
Killing Stoop|death from straight above, for one man only
Marching Song|tired men march faster when they sing
Long Roll|the drum is about to let loose an army
Cross Current|two seas slam shut like a door
Flashover|the fire is already over your head
Briar Burst|the road itself attacks
Confluence|two rivers are loaded like a shot
Twinfire Tower|two towers throw one fire
Twin Oak|two trees bend into one great bow
The Undertide|the road has a mouth, and the sea is in it
The Crucible|a pot that melts armies
The Deep Thicket|the thicket is watching you come in
Fusion|two cards melt into one better card'''
S={ # name: {s,v,l}
'The Warwolf':{'v':'from the ground a little to one side of the wolf’s jaws, the whole engine leaning over us and the throwing arm sweeping up diagonally against open sky'},
'Grand Muster':{'s':'the last army answering the roll call. An old, broad-shouldered standard-bearer in dented armour climbs onto the rubble of a broken castle gate and thrusts a huge torn red banner into the air, mouth open in a shout. Behind her a ragged army of soldiers, smiths and farmers raises its weapons as one dark, bristling mass','v':'from below at the foot of the rubble, the standard-bearer large and off centre, the banner sweeping across the picture','l':'cold blue-grey rain behind, the red banner as the one strong colour, torchlight along the edges of the armour'},
'Moonwheel':{'v':'low from the wet jetty, the whole wheel seen at a steep angle, off centre, standing out against the bright clouds'},
'Linchpin':{'s':'the one pin that holds the whole machine together. A massive golden pin as tall as a man is driven down through a ring of black iron gears set into the road, with a few heavy chains pulled tight from it into the dark. One scared engineer reaches up for the ring on top, not quite daring to touch it','v':'low from the side, close to the gears, the pin towering diagonally over us and the engineer small beside it'},
'Mother Oak':{'s':'the tree every other oak came from. An immense, ancient oak, much wider than it is tall, whose lowest branches rest on the ground like elbows. A tiny village of warm lamps shelters under a single branch','v':'from a hill, the whole tree large and a little off centre against an open evening sky'},
'Drowned Bastion':{'s':'a sunken fort whose garrison still keeps its post. One huge armoured guard, crusted with barnacles and with pale lit eyes, stands behind a rusted portcullis with a hand closed round a bar. Seawater pours down over his helmet, and more pale eyes wait in the dark behind him'},
'Sun Colossus':{'s':'a stone giant kindled to cut temple glass. A colossus of cracked black volcanic stone, with molten light in its joints and a broken gold sun disc behind its head, tears a glowing block of glass out of a cliff with one hand'},
'Rootwork Mortar':{'l':'acid green leaves and roots lit from the side, a flash of yellow-white fire at the mouth, deep blue-green forest behind'},
'Heartwood':{'s':'the living middle of a very old tree. A great fallen trunk has been split open, and its core is a heart-shaped piece of red-gold wood with glowing growth rings, still sending out new green twigs','l':'glowing red-gold wood and fresh green against the deep blue shadow of a barn, one sunbeam on the heart'},
'The Elder Grove':{'s':'the last grove that remembers. A few enormous ancient trees stand in a ring with their branches grown together into a roof. In the middle, in the only shaft of light, a white stag stands on a mossy stone and looks at us'},
'Graft':{'l':'fresh glowing green against rust red iron, soft window light on the hands, everything else in deep blue shadow'},
'Seed Vault':{'s':'every hedge he ever planted, in one room. A heavy round brass door in a stone wall has been pushed open from inside by a flood of young green vines. Behind it, rows of small seed drawers glow softly'},
'High Water':{'s':'the flood has passed the last mark. A lighthouse stands in a drowned village where only a few roofs still show, its beam sweeping over the water. In the beam, hooded drowned figures wade in from the sea','v':'from a rooftop just above the water, the lighthouse large to one side and the figures small and dark in its light'},
'Clockwork Relay':{'s':'a machine that repeats what it hears. A great brass horn on a wall of clockwork blares out a word so loudly that its cold breath bursts across the room. In front of it a soldier claps both hands over his ears','v':'from the side, the mouth of the horn huge in front, the soldier small beyond it'},
'Company Store':{'s':'everything a miner needs, on credit, for life. In the bright hatch of a small wooden shop in the snow, a smiling shopkeeper’s hand slides a pair of new boots forward and closes round a glowing blue crystal in the miner’s palm','v':'close on the two hands in the bright hatch, past the dark shoulder of the miner'},
'Undermine':{'s':'three weeks of digging, and one very short evening. A paved road splits open and a whole column of armoured soldiers slides into the hole as the tunnel beneath them collapses in a burst of fire','v':'from the edge of the hole, tilted, the broken road sloping down into the fire','l':'bright orange blast from below, black outlines of soldiers, cold green twilight above'},
'Paid in Full':{'l':'crimson wax and candle gold against deep bottle green cloth, the white glove as the brightest thing'},
'Stopped Clock':{'s':'nine minutes past four, for ever. The huge glowing face of a tower clock has cracked and stopped, and every raindrop in front of it hangs still in the air. A single crow is frozen in the middle of a wingbeat across it','v':'from just outside in the rain, close and at a slant, the clock face cut off by one side of the picture'},
'Master Movement':{'s':'take out any part and the rest stops. A clockmaker’s thin hand lowers one last small gold wheel into the open heart of a room-sized clockwork, and the great dark wheels nearest to it have just begun to turn and catch the light','l':'the small gold wheel shining, big copper and steel wheels fading into deep green shadow'},
'Fire Sale':{'s':'everything must go. One dead soldier in rusted armour staggers towards us out of a burning market with a pile of silk, lamps and silver in his arms, and all of it is on fire','v':'low and tilted, the soldier large in front, burning awnings blurred on both sides'},
'Tonic of Three':{'l':'three strong colours, blue, red and green, glowing against near-black violet'},
'Twinfire Tower':{'s':'two chimneys that share one fire. Two round towers of dark brick lean slightly towards each other with wide iron fire bowls on top, and a bridge of flame arcs from one to the other. One stoker with a coal basket crosses the walkway below, tiny'},
'Contraband':{'s':'the crate has always said turnips. In a dark smugglers’ cave a hand in a lace cuff lifts a turnip from a crate, and the blue glow of a hidden bottle in the straw lights it from below','v':'from inside the crate, close to the bottle, looking up at the hand and the face behind it in shadow'},
}
p='/mnt/project-files/mobile-game/card-art/page/cards.js'; t=open(p).read(); F=dict(l.split('|') for l in F.splitlines())
seen=set()
def line(m):
    l=m.group(0); n=re.match(r"\{n:'(.*?)'",l).group(1); seen.add(n)
    l=re.sub(r",f:'[^']*'",'',l); l=l.replace(",s:'",f",f:'{F[n]}',s:'",1)
    for k,v in S.get(n,{}).items(): l,c=re.subn(rf",{k}:'[^']*'",lambda _:f",{k}:'{v}'",l,count=1); assert c==1,(n,k)
    return l
t=re.sub(r"^\{n:'.*$",line,t,flags=re.M); assert seen==set(F),(seen^set(F)); assert set(S)<=seen
t=t.replace('n name, t type, s the scene,','n name, t type, f what it must say at a glance, s the scene,') if ' f what' not in t else t
open(p,'w').write(t); print(len(seen),'cards',len(S),'scenes changed')

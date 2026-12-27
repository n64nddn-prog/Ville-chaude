"""Builds every 3D asset of the game.  Run: python make_models.py  (needs `pip install bpy`)."""
import bpy, bmesh, math, os, random
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "models")
M = {}
def mat(n, rgb, rough=.6, metal=0.0, glow=0.0):
    if n not in M:
        m = bpy.data.materials.new(n); m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*rgb, 1)
        b.inputs["Roughness"].default_value = rough
        b.inputs["Metallic"].default_value = metal
        if glow:
            b.inputs["Emission Color"].default_value = (*rgb, 1)
            b.inputs["Emission Strength"].default_value = glow
        M[n] = m
    return M[n]
def clear():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
def finish(o, m, bev=0.0):
    o.data.materials.append(m)
    if bev:
        mod = o.modifiers.new("b", "BEVEL"); mod.width = bev; mod.segments = 2
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return o
def box(size, loc, m, bev=0.0, top=None):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o = bpy.context.object
    for v in o.data.vertices:
        sx, sy = (top if top and v.co.z > 0 else (1, 1))
        v.co = (v.co.x*size[0]*sx, v.co.y*size[1]*sy, v.co.z*size[2])
    return finish(o, m, bev)
def cyl(r, depth, loc, m, axis="Z", n=14, bev=0.0):
    rot = {"X": (0, math.pi/2, 0), "Y": (math.pi/2, 0, 0), "Z": (0, 0, 0)}[axis]
    bpy.ops.mesh.primitive_cylinder_add(vertices=n, radius=r, depth=depth, location=loc, rotation=rot)
    o = bpy.context.object
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return finish(o, m, bev)
def ball(r, loc, m):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=r, location=loc)
    return finish(bpy.context.object, m)
def join(parts, name, origin=(0, 0, 0)):
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts: p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    o = bpy.context.object; o.name = name; o.data.name = name
    bpy.context.scene.cursor.location = origin
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    return o
def export(name):
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_apply=True)
    clear()

tire = mat("tire", (.015, .015, .018), .9); rim = mat("rim", (.6, .62, .66), .25, 1)
glass = mat("glass", (.03, .08, .14), .08, .6); black = mat("black", (.03, .03, .035), .5)
head = mat("headlight", (1, .93, .7), .3, 0, 2); tail = mat("taillight", (1, .03, .02), .3, 0, 1.5)
chrome = mat("chrome", (.75, .77, .8), .15, 1)

def wheel(name, x, y, r, w):
    p = [cyl(r, w, (x, y, r), tire, "X", 18, .05), cyl(r*.62, w+.02, (x, y, r), rim, "X", 14)]
    for a in range(3):
        s = box((w+.05, r*1.1, .06), (x, y, r), black); s.rotation_euler.x = a*math.pi/3
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=False); p.append(s)
    join(p, name, (x, y, r))


def tube(a, b, r, m):
    from mathutils import Vector
    a, b = Vector(a), Vector(b); d = b - a
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=r, depth=d.length, location=(a+b)/2)
    o = bpy.context.object; o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return finish(o, m)

red = mat("red", (.6, .02, .02), .18, .6); yellow = mat("yellow", (.95, .6, .02), .18, .6)
blue = mat("blue", (.02, .18, .7), .18, .6); green = mat("green", (.05, .5, .1), .2, .5)
white = mat("white", (.85, .86, .9), .3, .3); neon = mat("neon", (.1, .9, 1), .3, 0, 3)

# vehicles face -Y (+Z in the game)
def racecar(name, paint, L, W, low, cabin, cy, wing=False, scoop=False, stripes=False):
    b = [box((W, L, .34), (0, 0, .5), paint, .1), box((W*.9, L*.3, .2), (0, -L*.33, .72), paint, .09, (.8, .7)),
         box((W*.96, L*.34, .3), (0, L*.3, .74), paint, .1),
         box((W*.84, cabin, low), (0, cy, .82+low/2), glass, .06, (.72, .5)),
         box((W*.56, cabin*.45, .07), (0, cy+.05, .85+low), paint, .03),
         box((W*1.02, .3, .12), (0, -L/2, .34), black, .03), box((W*.9, .2, .2), (0, L/2, .42), black, .03),
         box((W*.7, L*.7, .05), (0, 0, .27), neon)]
    for s in (-1, 1):
        b += [box((.5, .07, .1), (s*W*.3, -L/2-.01, .64), head), box((.55, .07, .09), (s*W*.27, L/2+.01, .78), tail),
              box((.12, L*.42, .16), (s*W*.5, 0, .4), black, .03), cyl(.09, .2, (s*W*.25, L/2+.08, .42), chrome, "Y")]
        if wing: b.append(box((.08, .14, .38), (s*W*.32, L/2-.2, 1.05), black))
        if stripes: b.append(box((.2, L*1.005, .02), (s*.2, 0, .895), white))
    if wing: b.append(box((W*1.04, .42, .07), (0, L/2-.16, 1.26), paint, .02))
    if scoop: b.append(box((.6, .8, .2), (0, -L*.28, .9), black, .06, (.8, .8)))
    join(b, "body")
    for n, sx, sy in (("fl", 1, -1), ("fr", -1, -1), ("rl", 1, 1), ("rr", -1, 1)):
        wheel("wheel_"+n, sx*(W/2-.04), sy*L*.33, .4, .36)
    export(name)
racecar("supercar", red, 4.4, 2.05, .4, 1.9, -.15, wing=True)
racecar("muscle", blue, 4.7, 2.0, .52, 1.7, .45, scoop=True, stripes=True)
racecar("drift", yellow, 4.3, 1.95, .5, 2.0, .2, wing=True)
racecar("rival", green, 4.4, 2.0, .46, 1.8, .15)

def bike(name, paint, dirt=False):
    h = .14 if dirt else 0
    b = [box((.34, .8, .34), (0, -.12, .82+h), paint, .12), box((.28, .75, .12), (0, .42, .9+h), black, .05),
         box((.24, .5, .3), (0, .05, .52+h), rim, .05), box((.22, .4, .14), (0, .8, .98+h*1.6), paint, .06),
         box((.2, .05, .07), (0, 1.02, .96+h*1.6), tail), cyl(.035, .8, (0, -.52, 1.2+h), black, "X"),
         cyl(.08, .85, (.2, .55, .55+h), chrome, "Y")]
    if dirt:
        b += [box((.3, .5, .07), (0, -.8, .98), paint, .02), box((.22, .12, .2), (0, -.62, 1.12), white, .04)]
    else:
        b += [box((.46, .4, .42), (0, -.62, .96), paint, .14), box((.34, .1, .22), (0, -.7, 1.24), glass, .04),
              box((.26, .06, .1), (0, -.83, .98), head), box((.36, .7, .2), (0, -.2, .56), paint, .08)]
    for s in (-1, 1):
        b.append(tube((s*.13, -.82, .38), (s*.12, -.52, 1.18+h), .045, chrome))
        b.append(tube((s*.14, .05, .5+h), (s*.14, .78, .38), .04, black))
    join(b, "body")
    wheel("wheel_f", 0, -.82, .38, .15); wheel("wheel_r", 0, .78, .38, .24)
    export(name)
bike("sportbike", red)
bike("dirtbike", green, True)

suit = mat("suit", (.03, .03, .04), .6); helm = mat("helmet", (.9, .9, .92), .15, .4); skin = mat("skin", (.55, .28, .15), .7)
b = [tube((0, .12, .12), (0, -.18, .72), .2, suit), ball(.23, (0, -.32, .98), helm), box((.3, .12, .12), (0, -.5, .98), glass, .03)]
for s in (-1, 1):
    b += [tube((s*.13, .12, .1), (s*.24, -.3, -.02), .09, suit), tube((s*.24, -.3, -.02), (s*.22, -.05, -.46), .075, suit),
          tube((s*.24, -.15, .66), (s*.33, -.38, .46), .065, suit), tube((s*.33, -.38, .46), (s*.3, -.62, .42), .055, suit),
          box((.12, .24, .1), (s*.22, -.08, -.5), black, .03)]
join(b, "body"); export("rider")

def building(name, w, h, rgb):
    wall = mat(name+"w", rgb, .85); lit = mat("winlit", (1, .75, .3), .3, 0, 1.6); random.seed(name)
    parts = [box((w, w, h), (0, 0, h/2), wall), box((w+.6, w+.6, .5), (0, 0, h+.25), black)]
    for fl in range(1, int((h-1)//4)):
        for i in range(5):
            u = -w/2 + (i+.5)*w/5
            for k in range(4):
                if random.random() > .55: continue
                a = k*math.pi/2; o = -w/2-.03
                me = bpy.data.meshes.new("w")
                me.from_pydata([(x*math.cos(a), x*math.sin(a), z) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [], [(0, 1, 2, 3)])
                ob = bpy.data.objects.new("w", me); ob.location = (u*math.cos(a) - o*math.sin(a), u*math.sin(a) + o*math.cos(a), fl*4+1)
                bpy.context.collection.objects.link(ob); me.materials.append(lit); parts.append(ob)
    join(parts, "body"); export(name)
building("build_a", 18, 30, (.07, .05, .12)); building("build_b", 18, 20, (.12, .07, .06)); building("build_c", 18, 46, (.03, .07, .12))

# checkpoint arch, road ramp, barrier, street lamp
join([box((.5, .5, 7), (-8, 0, 3.5), black), box((.5, .5, 7), (8, 0, 3.5), black), box((16.5, .4, .9), (0, 0, 7), neon)], "body"); export("arch")
pts = [(0, 0), (7, 2.1), (7.3, 2.1), (7.3, 0)]; n = len(pts); w = 6
me = bpy.data.meshes.new("k")
me.from_pydata([(x, y, z) for x in (-w/2, w/2) for y, z in pts], [],
               [tuple(range(n))[::-1], tuple(range(n, 2*n))] + [(i, (i+1) % n, (i+1) % n + n, i + n) for i in range(n)])
bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
o = bpy.data.objects.new("k", me); bpy.context.collection.objects.link(o); me.materials.append(mat("ramp", (.9, .35, .02), .6))
join([o], "body"); export("ramp")
join([box((.6, 4, 1.0), (0, 0, .5), white, .15), box((.62, 1.2, .4), (0, 0, .6), red)], "body"); export("barrier")
join([cyl(.1, 6, (0, 0, 3), black, n=8), box((1.4, .14, .1), (.65, 0, 6), black), box((.6, .3, .14), (1.3, 0, 5.9), head)], "body"); export("lamp")

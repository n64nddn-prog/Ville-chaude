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

def car(name, paint, L=4.4, W=1.95, cabin=(2.2, .62), cy=.25, police=False):
    # front of every vehicle points to -Y (becomes +Z in the game)
    b = [box((W, L, .52), (0, 0, .66), paint, .14),
         box((W*.92, cabin[0], cabin[1]), (0, cy, .92+cabin[1]/2), glass, .06, (.82, .62)),
         box((W*.77, cabin[0]*.6, .09), (0, cy, .94+cabin[1]), paint, .04),
         box((W*.96, .16, .22), (0, -L/2-.02, .52), black, .04),
         box((W*.96, .16, .22), (0, L/2+.02, .52), black, .04)]
    for s in (-1, 1):
        b += [box((.42, .08, .16), (s*W*.3, -L/2-.01, .76), head),
              box((.42, .08, .14), (s*W*.3, L/2+.01, .78), tail),
              box((.2, .24, .14), (s*(W/2+.1), cy-cabin[0]*.42, 1.02), paint, .03)]
    if police:
        white = mat("white", (.85, .86, .88), .4)
        b += [box((W+.02, 1.5, .36), (0, .2, .68), white, .03),
              box((.55, .26, .16), (-.3, cy, 1.04+cabin[1]), mat("red", (1, .02, .02), .3, 0, 3)),
              box((.55, .26, .16), (.3, cy, 1.04+cabin[1]), mat("blue", (.02, .1, 1), .3, 0, 3))]
    join(b, "body")
    for n, sx, sy in (("fl", 1, -1), ("fr", -1, -1), ("rl", 1, 1), ("rr", -1, 1)):
        wheel("wheel_"+n, sx*(W/2-.08), sy*L*.32, .42, .32)
    export(name)

car("sedan", mat("paint", (.55, .04, .04), .25, .5))
car("sport", mat("paint", (.95, .55, .02), .2, .6), L=4.2, W=2.05, cabin=(1.8, .46), cy=.35)
car("police", mat("navy", (.012, .018, .05), .3, .5), police=True)

p = mat("bikepaint", (.02, .35, .75), .2, .6)
b = [box((.34, .9, .34), (0, -.15, .82), p, .12), box((.3, .75, .14), (0, .45, .86), black, .06),
     box((.26, .5, .3), (0, .05, .52), rim, .05), box((.3, .35, .2), (0, .85, .9), p, .08),
     box((.42, .26, .3), (0, -.68, 1.02), p, .1), box((.3, .06, .14), (0, -.82, 1.0), head),
     box((.2, .05, .08), (0, 1.03, .9), tail), cyl(.035, .78, (0, -.55, 1.2), black, "X"),
     cyl(.08, .9, (.2, .55, .45), chrome, "Y")]
for s in (-1, 1):
    f = box((.07, .09, .9), (s*.13, -.66, .72), chrome); f.rotation_euler.x = -.32
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False); b.append(f)
join(b, "body")
wheel("wheel_f", 0, -.82, .38, .18); wheel("wheel_r", 0, .78, .38, .26)
export("moto")

def person(name, shirt, pants, hat=None, hair=(.04, .02, .01)):
    skin = mat("skin", (.55, .28, .15), .7); sh = mat(name+"shirt", shirt, .8); pa = mat(name+"pants", pants, .8)
    b = [box((.52, .3, .66), (0, 0, 1.2), sh, .1), ball(.19, (0, 0, 1.72), skin),
         ball(.19, (0, .03, 1.78), mat(name+"hair", hair, .9))]
    for s in (-1, 1): b.append(ball(.028, (s*.07, -.175, 1.74), black))
    if hat: b += [cyl(.21, .12, (0, 0, 1.91), mat(name+"hat", hat, .6)), box((.26, .18, .03), (0, -.22, 1.87), mat(name+"hat", hat))]
    join(b, "body")
    for n, s in (("l", 1), ("r", -1)):
        join([box((.21, .24, .8), (s*.13, 0, .48), pa, .06), box((.23, .36, .13), (s*.13, -.05, .065), black, .04)],
             "leg_"+n, (s*.13, 0, .9))
        join([box((.15, .18, .42), (s*.36, 0, 1.3), sh, .05), box((.12, .13, .3), (s*.36, 0, .96), skin, .04)],
             "arm_"+n, (s*.36, 0, 1.47))
    export(name)

person("hero", (.05, .05, .06), (.04, .09, .22))
person("cop", (.02, .05, .2), (.01, .015, .05), hat=(.01, .02, .09))
person("thug", (.45, .02, .03), (.05, .05, .05), hat=(.45, .02, .03))
person("civil", (.12, .4, .2), (.25, .18, .1), hair=(.4, .22, .05))

gun = mat("gunmetal", (.06, .065, .075), .35, .8); wood = mat("wood", (.22, .08, .02), .6)
def gunfile(name, parts):
    join(parts, "body"); export(name)
gunfile("pistol", [box((.09, .34, .1), (0, -.1, .03), gun, .015), box((.08, .11, .18), (0, .02, -.08), black, .02)])
gunfile("smg", [box((.11, .5, .15), (0, -.12, .02), gun, .02), cyl(.03, .25, (0, -.48, .04), black, "Y"),
                box((.07, .09, .26), (0, -.14, -.17), black, .01), box((.08, .11, .18), (0, .08, -.11), black, .02)])
gunfile("shotgun", [cyl(.035, .9, (0, -.35, .05), gun, "Y"), cyl(.045, .35, (0, -.42, -.025), wood, "Y"),
                    box((.1, .34, .14), (0, .06, 0), gun, .02), box((.09, .36, .13), (0, .39, -.05), wood, .03)])

def building(name, w, h, rgb):
    wall = mat(name+"wall", rgb, .85); lit = mat("winlit", (1, .72, .3), .3, 0, 1.2)
    random.seed(name)
    parts = [box((w, w, h), (0, 0, h/2), wall), box((w+.6, w+.6, .5), (0, 0, h+.25), black),
             box((w+.3, w+.3, .3), (0, 0, 3.6), black), box((w*.25, w*.25, 1.6), (w*.2, w*.15, h+1.2), gun)]
    n = int(w//3.2)
    for fl in range(1, int((h-1)//3.4)):
        for i in range(n):
            u = -w/2 + (i+.5)*w/n
            for k in range(4):
                a = k*math.pi/2
                m = lit if random.random() < .22 else glass
                bm_loc = (u*math.cos(a) - (-w/2-.02)*math.sin(a), u*math.sin(a) + (-w/2-.02)*math.cos(a), fl*3.4+2.1)
                me = bpy.data.meshes.new("w"); hw = 1.0
                vs = [(x*math.cos(a), x*math.sin(a), z) for x, z in ((-hw, -.9), (hw, -.9), (hw, .9), (-hw, .9))]
                me.from_pydata(vs, [], [(0, 1, 2, 3)]); o = bpy.data.objects.new("w", me)
                o.location = bm_loc; bpy.context.collection.objects.link(o); me.materials.append(m); parts.append(o)
    for k in range(4):
        a = k*math.pi/2
        d = box((w*.7, .12, 2.6), (math.sin(a)*(w/2), -math.cos(a)*(w/2), 1.5), glass); d.rotation_euler.z = a; parts.append(d)
    join(parts, "body"); export(name)
building("build_a", 18, 34, (.35, .12, .07))
building("build_b", 18, 24, (.5, .42, .28))
building("build_c", 18, 52, (.08, .14, .2))
building("build_d", 18, 14, (.3, .3, .32))

trunk = mat("trunk", (.14, .07, .02), .9); leaf = mat("leaf", (.04, .22, .05), .9)
join([cyl(.2, 3, (0, 0, 1.5), trunk, n=8), ball(1.5, (0, 0, 3.8), leaf), ball(1.0, (.7, .3, 4.6), leaf)], "body"); export("tree")
join([cyl(.09, 5, (0, 0, 2.5), gun, n=8), box((1.2, .12, .1), (.55, 0, 5), gun), box((.45, .25, .14), (1.1, 0, 4.92), head)], "body"); export("lamp")

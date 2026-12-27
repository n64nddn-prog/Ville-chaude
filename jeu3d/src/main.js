import * as THREE from "three";
import { GLTFLoader } from "three/examples/jsm/loaders/GLTFLoader.js";

const $ = id => document.getElementById(id);
const rand = (a, b) => a + Math.random() * (b - a), pick = a => a[Math.random() * a.length | 0];
const clamp = THREE.MathUtils.clamp, V = (x = 0, y = 0, z = 0) => new THREE.Vector3(x, y, z);
const wrap = a => Math.atan2(Math.sin(a), Math.cos(a));
const BLOCK = 46, ROAD = 16, CELL = BLOCK + ROAD, N = 7, HALF = N * CELL / 2;
const road = i => -HALF + i * CELL;            // road centre lines, i = 0..N

const renderer = new THREE.WebGLRenderer({ antialias: true });
renderer.setPixelRatio(Math.min(devicePixelRatio, 1.6)); document.body.prepend(renderer.domElement);
const scene = new THREE.Scene(); scene.background = new THREE.Color(0xe89a6a); scene.fog = new THREE.Fog(0xe89a6a, 90, 330);
const camera = new THREE.PerspectiveCamera(65, 1, .3, 600);
const resize = () => { renderer.setSize(innerWidth, innerHeight); camera.aspect = innerWidth / innerHeight; camera.updateProjectionMatrix(); };
addEventListener("resize", resize); resize();
scene.add(new THREE.HemisphereLight(0xffe2c4, 0x35405a, 2.2));
const sun = new THREE.DirectionalLight(0xffc48a, 2.4); sun.position.set(60, 90, 30); scene.add(sun);

const assets = {};
const loader = new GLTFLoader();
await Promise.all(Object.entries(window.MODELS).map(async ([n, b64]) => {
  const buf = Uint8Array.from(atob(b64), c => c.charCodeAt(0)).buffer;
  assets[n] = (await loader.parseAsync(buf, "")).scene;
}));
const make = n => { const o = assets[n].clone(true); scene.add(o); return o; };

/* ---------- city ---------- */
const flat = (w, d, color, x, z, y) => {
  const m = new THREE.Mesh(new THREE.PlaneGeometry(w, d), new THREE.MeshLambertMaterial({ color }));
  m.rotation.x = -Math.PI / 2; m.position.set(x, y, z); scene.add(m); return m;
};
flat(HALF * 2 + 400, HALF * 2 + 400, 0x3d4a35, 0, 0, -.05);
flat(HALF * 2 + ROAD, HALF * 2 + ROAD, 0x2b2b30, 0, 0, 0);
const solids = [], places = {}, lots = {}, ramps = [];
const put = (name, x, z, ry = 0) => (lots[name] ||= []).push([x, z, ry]);
const SPECIAL = { "3,3": "start", "5,1": "bank", "1,5": "ammo", "1,1": "gang", "5,5": "park" };
for (let i = 0; i < N; i++) for (let j = 0; j < N; j++) {
  const cx = road(i) + CELL / 2, cz = road(j) + CELL / 2, kind = SPECIAL[i + "," + j];
  flat(BLOCK, BLOCK, kind === "park" || kind === "gang" ? 0x4f6b3a : 0x9a948c, cx, cz, .02);
  if (kind) places[kind] = V(cx, 0, cz);
  for (const s of [-1, 1]) { put("lamp", cx + s * 21, cz + 22, 0); put("tree", cx + 22, cz + s * 10); }
  if (kind === "park") { for (let k = 0; k < 14; k++) put("tree", cx + rand(-18, 18), cz + rand(-18, 18)); continue; }
  if (kind === "start" || kind === "gang") continue;
  if (kind === "bank" || kind === "ammo") {
    const m = make("build_d"); m.position.set(cx, 0, cz - 8);
    solids.push([cx - 9, cx + 9, cz - 17, cz + 1]);
    const c = document.createElement("canvas"); c.width = 256; c.height = 64;
    const g = c.getContext("2d"); g.fillStyle = "#111"; g.fillRect(0, 0, 256, 64); g.fillStyle = "#ffd23f";
    g.font = "bold 40px sans-serif"; g.textAlign = "center"; g.fillText(kind === "bank" ? "BANK" : "GUNS", 128, 46);
    const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: new THREE.CanvasTexture(c) }));
    s.scale.set(12, 3, 1); s.position.set(cx, 18, cz + 1); scene.add(s);
    places[kind] = V(cx, 0, cz + 8); continue;
  }
  for (const dx of [-11, 11]) for (const dz of [-11, 11]) {
    put(pick(["build_a", "build_b", "build_c", "build_d"]), cx + dx, cz + dz);
  }
  solids.push([cx - 20, cx + 20, cz - 20, cz + 20]);
}
const dummy = new THREE.Object3D();
for (const [name, list] of Object.entries(lots)) {
  assets[name].updateMatrixWorld(true);
  assets[name].traverse(o => {
    if (!o.isMesh) return;
    const im = new THREE.InstancedMesh(o.geometry, o.material, list.length);
    list.forEach(([x, z, ry], k) => {
      dummy.position.set(x, 0, z); dummy.rotation.set(0, ry, 0); dummy.updateMatrix();
      im.setMatrixAt(k, dummy.matrix.clone().multiply(o.matrixWorld));
    });
    scene.add(im);
  });
}
for (let i = 0; i <= N; i++) for (let k = -HALF; k < HALF; k += 8) {
  flat(.3, 3, 0xd8c25a, road(i), k, .03); flat(3, .3, 0xd8c25a, k, road(i), .03);
}
// stunt ramps (launch toward +z)
for (const [x, z] of [[road(3) + 4, road(4) + 24], [road(1) - 4, road(2) + 20], [road(6) + 4, road(5) + 20]]) {
  const g = new THREE.BoxGeometry(5, .3, 10), m = new THREE.Mesh(g, new THREE.MeshLambertMaterial({ color: 0xc87f20 }));
  m.rotation.x = -Math.atan(2.6 / 10); m.position.set(x, 1.3, z); scene.add(m); ramps.push({ x, z0: z - 5, len: 10, h: 2.6, w: 2.8 });
}
const groundAt = (x, z) => {
  for (const r of ramps) if (Math.abs(x - r.x) < r.w && z >= r.z0 && z <= r.z0 + r.len) return (z - r.z0) / r.len * r.h;
  return 0;
};
function collide(p, rad) {             // pushes p out of walls, returns hit normal
  let hit = null;
  for (const [x0, x1, z0, z1] of solids) {
    const qx = clamp(p.x, x0, x1), qz = clamp(p.z, z0, z1), dx = p.x - qx, dz = p.z - qz, d = Math.hypot(dx, dz);
    if (d >= rad) continue;
    let nx, nz, push;
    if (d > 1e-4) { nx = dx / d; nz = dz / d; push = rad - d; }
    else {
      const e = [[p.x - x0, -1, 0], [x1 - p.x, 1, 0], [p.z - z0, 0, -1], [z1 - p.z, 0, 1]].sort((a, b) => a[0] - b[0])[0];
      nx = e[1]; nz = e[2]; push = e[0] + rad;
    }
    p.x += nx * push; p.z += nz * push; hit = V(nx, 0, nz);
  }
  const L = HALF + ROAD / 2 - rad;
  if (Math.abs(p.x) > L) { hit = V(-Math.sign(p.x), 0, 0); p.x = clamp(p.x, -L, L); }
  if (Math.abs(p.z) > L) { hit = V(0, 0, -Math.sign(p.z)); p.z = clamp(p.z, -L, L); }
  return hit;
}
const blocked = (a, b) => {
  for (let t = .05; t < 1; t += .05) {
    const x = a.x + (b.x - a.x) * t, z = a.z + (b.z - a.z) * t;
    if (solids.some(s => x > s[0] && x < s[1] && z > s[2] && z < s[3])) return true;
  }
  return false;
};

/* ---------- audio ---------- */
let ac;
function sfx(freq, dur, type = "square", vol = .08) {
  if (!ac) return;
  const o = ac.createOscillator(), g = ac.createGain(), t = ac.currentTime;
  o.type = type; o.frequency.setValueAtTime(freq, t); o.frequency.exponentialRampToValueAtTime(30, t + dur);
  g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(.001, t + dur);
  o.connect(g).connect(ac.destination); o.start(t); o.stop(t + dur);
}

/* ---------- vehicles ---------- */
const SPECS = {
  sedan:  { top: 34, acc: 14, turn: 1.9, grip: 7,  mass: 1.4, r: 1.4, hp: 110 },
  sport:  { top: 48, acc: 22, turn: 2.2, grip: 6,  mass: 1.2, r: 1.4, hp: 100 },
  police: { top: 40, acc: 18, turn: 2.1, grip: 7,  mass: 1.6, r: 1.4, hp: 150 },
  moto:   { top: 52, acc: 26, turn: 2.7, grip: 9,  mass: .45, r: .7,  hp: 70 },
};
const cars = [];
function addCar(type, x, z, yaw, ai = null) {
  const mesh = make(type); mesh.rotation.order = "YXZ";
  const c = { type, ...SPECS[type], mesh, pos: mesh.position, yaw, vel: V(), vy: 0, air: false, ai, steer: 0, pitch: 0, roll: 0,
    wheels: mesh.children.filter(o => o.name.startsWith("wheel")), throttle: 0, hand: false, boost: false, dead: 0 };
  c.pos.set(x, 0, z); cars.push(c); return c;
}
function drive(c, dt) {
  const f = V(Math.sin(c.yaw), 0, Math.cos(c.yaw)), r = V(f.z, 0, -f.x), bike = c.type === "moto";
  let vf = c.vel.dot(f), vr = c.vel.dot(r);
  const before = vf;
  if (c.dead) { c.throttle = 0; c.boost = false; }
  if (!c.air) {
    const top = c.top * (c.boost ? 1.25 : 1);
    if (c.throttle > 0) vf += c.acc * (c.boost ? 1.5 : 1) * c.throttle * Math.max(0, 1 - vf / top) * dt;
    if (c.throttle < 0) vf += c.throttle * (vf > 0 ? 30 : c.acc * .6) * dt;
    vf = Math.max(vf, -12);
    vf -= vf * (.12 + (c.throttle ? 0 : .5) + (c.hand ? 1.1 : 0)) * dt;
    // tyre grip: handbrake or very hard cornering lets the rear slide (drift)
    const grip = c.hand ? 1.4 : Math.abs(vr) > 9 ? c.grip * .45 : c.grip;
    vr *= Math.exp(-grip * dt);
    const speedSteer = clamp(vf / 7, -1, 1) / (1 + Math.abs(vf) / (bike ? 50 : 38));
    const yawRate = c.steer * c.turn * speedSteer * (c.hand ? 1.45 : 1);
    c.yaw += yawRate * dt;
    c.vel.copy(f).multiplyScalar(vf).addScaledVector(r, vr);
    // weight transfer: suspension pitch and roll (bikes lean INTO the turn)
    const lean = bike ? -Math.atan(vf * yawRate / 22) : clamp(vf * yawRate * .0032, -.1, .1);
    c.roll += (lean - c.roll) * Math.min(1, 7 * dt);
    const squat = bike && c.boost && c.throttle > 0 && vf > 4 ? -.38 : clamp(-(vf - before) / Math.max(dt, .001) * .004, -.08, .08);
    c.pitch += (squat - c.pitch) * Math.min(1, 5 * dt);
  }
  c.pos.addScaledVector(c.vel, dt);
  const g = groundAt(c.pos.x, c.pos.z);
  c.vy -= 24 * dt; c.pos.y += c.vy * dt;
  if (c.pos.y <= g) {
    if (c.air && c.vy < -13) { damageCar(c, -c.vy - 10); sfx(90, .2, "sawtooth"); }
    const climb = c.air ? 0 : (g - c.pos.y + c.vy * dt) / Math.max(dt, .001);
    c.pos.y = g; c.vy = clamp(climb, 0, 14); c.air = false;
  } else if (c.pos.y > g + .25) { c.air = true; c.pitch += .25 * dt; }
  const n = collide(c.pos, c.r);
  if (n) {
    const vn = c.vel.dot(n);
    if (vn < 0) {
      c.vel.addScaledVector(n, -1.35 * vn); c.vel.multiplyScalar(.82);
      if (-vn > 9) { damageCar(c, (-vn - 9) * 2); sfx(120, .18, "sawtooth"); }
      if (bike && -vn > 15 && c === P.car) eject(vn);
    }
  }
  c.mesh.rotation.set(c.pitch - (c.air ? 0 : groundAt(c.pos.x, c.pos.z + 1) > g ? .25 : 0), c.yaw, c.roll);
  for (const w of c.wheels) {
    w.rotation.order = "YXZ"; w.rotation.x += vf * dt / .4;
    if (w.name.startsWith("wheel_f")) w.rotation.y = c.steer * .4;
  }
}
function damageCar(c, d) {
  if (c.dead) return;
  c.hp -= d;
  if (c === P.car && d > 6) hurt(d * .15);
  if (c.hp <= 0) explode(c);
}
function explode(c) {
  c.dead = 1; c.ai = null; boom(c.pos, 60); sfx(70, .8, "sawtooth", .2);
  const burnt = new THREE.MeshLambertMaterial({ color: 0x151515 });
  c.mesh.traverse(o => { if (o.isMesh) o.material = burnt; });
  c.vy = 9; c.air = true;
  if (c === P.car) { eject(-18); hurt(45); }
  if (c.pos.distanceTo(P.pos) < 8) hurt(30);
  setTimeout(() => { scene.remove(c.mesh); cars.splice(cars.indexOf(c), 1); spawnTraffic(); }, 9000);
}
function bumpCars() {
  for (let i = 0; i < cars.length; i++) for (let j = i + 1; j < cars.length; j++) {
    const a = cars[i], b = cars[j], dx = b.pos.x - a.pos.x, dz = b.pos.z - a.pos.z, d = Math.hypot(dx, dz), min = a.r + b.r + .3;
    if (d >= min || d < 1e-4 || Math.abs(a.pos.y - b.pos.y) > 1.5) continue;
    const n = V(dx / d, 0, dz / d), o = min - d, ma = a.mass, mb = b.mass;
    a.pos.addScaledVector(n, -o * mb / (ma + mb)); b.pos.addScaledVector(n, o * ma / (ma + mb));
    const rel = a.vel.clone().sub(b.vel).dot(n);
    if (rel <= 0) continue;
    const J = 1.4 * rel / (1 / ma + 1 / mb);
    a.vel.addScaledVector(n, -J / ma); b.vel.addScaledVector(n, J / mb);
    if (rel > 8) { damageCar(a, rel * .8 / ma); damageCar(b, rel * .8 / mb); sfx(150, .15, "sawtooth"); }
    if ((a === P.car || b === P.car) && rel > 10) {
      const other = a === P.car ? b : a;
      if (other.type === "police") crime(1);
      if (P.car.type === "moto" && rel > 18) eject(-rel);
    }
  }
}

/* ---------- people ---------- */
const people = [];
function addPerson(kind, x, z) {
  const mesh = make(kind); mesh.rotation.order = "YXZ";
  const p = { kind, mesh, pos: mesh.position, yaw: rand(-3, 3), hp: kind === "civil" ? 30 : 60, down: 0, vel: V(), vy: 0, shot: rand(1, 2), panic: 0, step: rand(0, 6),
    limbs: Object.fromEntries(mesh.children.map(o => [o.name, o])) };
  p.pos.set(x, 0, z); people.push(p); return p;
}
function walk(p, speed, dt) {
  p.step += speed * dt * 1.7;
  const s = Math.sin(p.step) * Math.min(1, speed / 3) * .8;
  if (p.limbs.leg_l) { p.limbs.leg_l.rotation.x = s; p.limbs.leg_r.rotation.x = -s; p.limbs.arm_l.rotation.x = -s; p.limbs.arm_r.rotation.x = s; }
}
function knock(p, vel, up, dmg) {
  p.hp -= dmg; p.vel.copy(vel); p.vy = up; p.down = p.hp <= 0 ? 8 : 2.5; p.panic = 6;
}
function updatePerson(p, dt) {
  if (p.down > 0) {                                    // thrown body: gravity, friction, tumble
    p.down -= dt; p.vy -= 24 * dt; p.pos.addScaledVector(p.vel, dt); p.pos.y = Math.max(0, p.pos.y + p.vy * dt);
    if (p.pos.y === 0) { p.vel.multiplyScalar(Math.exp(-6 * dt)); p.vy = 0; }
    collide(p.pos, .4); p.mesh.rotation.x += (-1.55 - p.mesh.rotation.x) * Math.min(1, 9 * dt);
    if (p.down <= 0 && p.hp <= 0) { scene.remove(p.mesh); people.splice(people.indexOf(p), 1); if (p.kind === "civil") spawnCivil(); }
    else if (p.down <= 0) p.mesh.rotation.x = 0;
    return;
  }
  const to = V().subVectors(P.pos, p.pos), d = to.length();
  let speed = 1.6;
  const hostile = (p.kind === "cop" && stars > 0) || (p.kind === "thug" && d < 45);
  if (hostile) {
    p.yaw = Math.atan2(to.x, to.z); const see = d < 30 && !blocked(p.pos, P.pos);
    speed = see && d < 14 ? 0 : 4.2;
    p.shot -= dt;
    if (see && p.shot <= 0) {
      p.shot = rand(.9, 1.8); tracer(p.pos.clone().setY(1.3), P.pos.clone().setY(1.2)); sfx(300, .1);
      if (Math.random() < (P.car ? .25 : .55) * (1 - d / 45)) P.car ? damageCar(P.car, 6) : hurt(7);
    }
  } else if (p.panic > 0) { p.panic -= dt; p.yaw = Math.atan2(-to.x, -to.z); speed = 5; }
  else if (Math.random() < dt * .25) p.yaw += pick([-1.57, 1.57]);
  if (p.kind === "thug" && !hostile) speed = 0;
  p.pos.x += Math.sin(p.yaw) * speed * dt; p.pos.z += Math.cos(p.yaw) * speed * dt;
  if (collide(p.pos, .4)) p.yaw += 1.6;
  p.mesh.rotation.set(0, p.yaw, 0); walk(p, speed, dt);
  for (const c of cars) {
    const v = c.vel.length();
    if (Math.abs(c.pos.x - p.pos.x) < c.r + .5 && Math.abs(c.pos.z - p.pos.z) < c.r + .5 && v > 5) {
      knock(p, c.vel.clone().multiplyScalar(.8), 3 + v * .18, v * 3);
      c.vel.multiplyScalar(.93); sfx(100, .12, "triangle", .15);
      if (c === P.car) crime(p.kind === "cop" ? 2 : p.kind === "civil" ? 1 : 0);
      break;
    }
  }
}
const sidewalk = () => [road(Math.random() * N | 0) + pick([10, CELL - 10]), rand(-HALF, HALF)];
function spawnCivil() { addPerson("civil", ...sidewalk()); }

/* ---------- traffic: follows lanes, turns at intersections ---------- */
function spawnTraffic(type = pick(["sedan", "sedan", "sedan", "sport", "moto"])) {
  const i = Math.random() * (N + 1) | 0, dir = pick([0, 1, 2, 3]), t = rand(-HALF, HALF);
  const ax = dir % 2 === 0, sgn = dir < 2 ? 1 : -1;
  const x = ax ? road(i) - 4 * sgn : t, z = ax ? t : road(i) + 4 * sgn;
  if (V(x, 0, z).distanceTo(P.pos) < 35) return setTimeout(() => spawnTraffic(type), 500);
  addCar(type, x, z, ax ? (sgn > 0 ? 0 : Math.PI) : sgn * Math.PI / 2, { kind: "traffic", turned: null });
}
function think(c, dt) {
  const a = c.ai, f = V(Math.sin(c.yaw), 0, Math.cos(c.yaw));
  if (a.kind === "police") {
    if (!stars) { a.kind = "traffic"; a.heading = null; return; }
    const d = c.pos.distanceTo(P.pos);
    let tx = P.pos.x, tz = P.pos.z;
    if (d > 20 && blocked(c.pos, P.pos)) {             // route along the street grid
      const near = v => road(clamp(Math.round((v + HALF) / CELL), 0, N));
      const nx = near(c.pos.x), nz = near(c.pos.z);
      if (Math.abs(c.pos.x - nx) < 8 && Math.abs(tz - c.pos.z) > 12) { tx = nx; tz = c.pos.z + Math.sign(tz - c.pos.z) * 14; }
      else if (Math.abs(c.pos.z - nz) < 8) { tz = nz; tx = c.pos.x + Math.sign(tx - c.pos.x) * 14; }
      else { tx = nx; tz = nz; }
    }
    const diff = wrap(Math.atan2(tx - c.pos.x, tz - c.pos.z) - c.yaw);
    c.steer = clamp(diff * 2, -1, 1);
    c.throttle = !P.car && d < 9 ? -1 : Math.abs(diff) > 1 ? .4 : 1;
    if (!P.car && d < 9 && Math.abs(c.vel.dot(f)) < 2) c.throttle = 0;
    a.stuck = c.vel.length() < 2 && d > 12 ? (a.stuck || 0) + dt : 0;
    if (a.stuck > 1.5) a.back = 1;
    if (a.back > 0) { a.back -= dt; c.throttle = -1; c.steer = -c.steer; }
    return;
  }
  if (a.heading == null) a.heading = Math.round(c.yaw / (Math.PI / 2)) * Math.PI / 2;
  const hx = Math.round(Math.sin(a.heading)), hz = Math.round(Math.cos(a.heading));
  const along = hx ? c.pos.x : c.pos.z, dirSign = hx || hz;
  const k = Math.round((along + HALF) / CELL);
  if (Math.abs(along - road(k)) < 3 && a.turned !== k + "," + hx + "," + hz) {
    const opts = [0, 0, Math.PI / 2, -Math.PI / 2].map(t => a.heading + t).filter(h => {
      const nx = c.pos.x + Math.sin(h) * 30, nz = c.pos.z + Math.cos(h) * 30;
      return Math.abs(nx) < HALF && Math.abs(nz) < HALF;
    });
    a.heading = opts.length ? pick(opts) : a.heading + Math.PI;
    a.turned = k + "," + Math.round(Math.sin(a.heading)) + "," + Math.round(Math.cos(a.heading));
  }
  // steer toward a point ahead in the right-hand lane
  const x = Math.round(Math.sin(a.heading)), z = Math.round(Math.cos(a.heading));
  const lane = v => road(clamp(Math.round((v + HALF) / CELL), 0, N));
  const tx = x ? c.pos.x + x * 10 : lane(c.pos.x) - z * 4, tz = z ? c.pos.z + z * 10 : lane(c.pos.z) + x * 4;
  c.steer = clamp(wrap(Math.atan2(tx - c.pos.x, tz - c.pos.z) - c.yaw) * 2, -1, 1);
  const ahead = c.pos.clone().addScaledVector(f, 7);
  const wait = cars.some(o => o !== c && o.pos.distanceTo(ahead) < 4) || (!P.car && P.pos.distanceTo(ahead) < 4);
  c.throttle = wait ? (c.vel.dot(f) > 1 ? -1 : 0) : c.vel.dot(f) < 11 ? .7 : 0;
}

/* ---------- effects ---------- */
const fx = [];
function tracer(a, b) {
  const l = new THREE.Line(new THREE.BufferGeometry().setFromPoints([a, b]), new THREE.LineBasicMaterial({ color: 0xffe08a }));
  scene.add(l); fx.push({ o: l, t: .06 });
}
const sparkGeo = new THREE.BoxGeometry(.35, .35, .35);
function boom(pos, n, color = 0xff7a18) {
  for (let i = 0; i < n; i++) {
    const m = new THREE.Mesh(sparkGeo, new THREE.MeshBasicMaterial({ color: n > 10 && i % 3 === 0 ? 0x333333 : color }));
    m.position.copy(pos).y += .8; scene.add(m);
    const s = n > 10 ? 12 : 4; fx.push({ o: m, t: rand(.3, 1), v: V(rand(-s, s), rand(2, s), rand(-s, s)) });
  }
}

/* ---------- player, wanted level, missions ---------- */
const P = { mesh: make("hero"), car: null, hp: 100, money: 200, yaw: 0, vy: 0, down: 0, vel: V(), cool: 0, gun: 0, step: 0 };
P.pos = P.mesh.position; P.mesh.rotation.order = "YXZ"; P.limbs = Object.fromEntries(P.mesh.children.map(o => [o.name, o]));
P.pos.copy(places.start);
const GUNS = [
  { name: "Pistol", model: "pistol", dmg: 25, rate: .35, pellets: 1, spread: .01, ammo: 90, price: 0, owned: true },
  { name: "SMG", model: "smg", dmg: 14, rate: .09, pellets: 1, spread: .05, ammo: 0, price: 900, owned: false },
  { name: "Shotgun", model: "shotgun", dmg: 18, rate: .8, pellets: 7, spread: .09, ammo: 0, price: 1500, owned: false },
];
let held;
function holdGun() {
  if (held) held.removeFromParent();
  held = assets[GUNS[P.gun].model].clone(true); held.position.set(0, -.55, .12); held.rotation.x = Math.PI / 2;
  (P.limbs.arm_r || P.mesh).add(held);
}
holdGun();
let stars = 0, heat = 0, copTimer = 0;
function crime(n) { if (!n) return; stars = Math.min(5, Math.max(stars + (n > 1 || Math.random() < .35 ? 1 : 0), n)); heat = 20; }
let msgT = 0;
const say = (t, s = 3) => { $("msg").textContent = t; msgT = s; };
function hurt(d) { if (P.hp <= 0) return; P.hp -= d; if (P.hp <= 0) respawn("WASTED"); }
function respawn(text) {
  say(text, 4); P.car = null; P.mesh.visible = true; P.down = 0;
  P.money = Math.max(0, P.money - 150); P.hp = 100; stars = 0; P.pos.copy(places.start); P.vel.set(0, 0, 0); P.mesh.rotation.set(0, 0, 0);
  if (mission.active) endMission(false);
}
function eject(impact) {
  const c = P.car; if (!c) return;
  P.car = null; P.mesh.visible = true; P.pos.copy(c.pos).y += 1.2;
  P.vel.copy(c.vel).multiplyScalar(.6).add(V(Math.sin(c.yaw), 0, Math.cos(c.yaw)).multiplyScalar(Math.abs(impact) * .5));
  P.vy = 8; P.down = 1.6; hurt(Math.abs(impact) * .6);
}
const MISSIONS = [
  { id: "bank", name: "Bank Heist", at: () => places.bank },
  { id: "gang", name: "Gang War", at: () => places.gang },
  { id: "steal", name: "Hot Wheels", at: () => places.park },
];
const mission = { i: 0, active: null, step: 0, t: 0 };
const ring = new THREE.Mesh(new THREE.CylinderGeometry(3, 3, 5, 24, 1, true),
  new THREE.MeshBasicMaterial({ color: 0xffd23f, transparent: true, opacity: .35, side: THREE.DoubleSide }));
scene.add(ring);
function startMission() {
  const m = MISSIONS[mission.i]; mission.active = m.id; mission.step = 0; mission.t = 0;
  if (m.id === "bank") say("Stay in the circle and crack the vault!");
  if (m.id === "gang") {
    say("Clear out the Red Caps!"); P.gunsUp = true;
    for (let k = 0; k < 8; k++) addPerson("thug", places.gang.x + rand(-18, 18), places.gang.z + rand(-18, 18));
  }
  if (m.id === "steal") { say("Steal the sports car in the park"); mission.car = addCar("sport", places.park.x + 8, places.park.z, 0); }
}
function endMission(win, pay = 0) {
  if (win) { P.money += pay; say("MISSION PASSED +$" + pay); mission.i = (mission.i + 1) % MISSIONS.length; sfx(880, .5, "triangle", .15); }
  else say("MISSION FAILED");
  for (const p of [...people]) if (p.kind === "thug") { scene.remove(p.mesh); people.splice(people.indexOf(p), 1); }
  mission.active = null; mission.cool = 4;
}
function updateMission(dt) {
  mission.cool = (mission.cool || 0) - dt;
  const m = MISSIONS[mission.i];
  let goal = m.at(), text = "★ " + m.name + ": go to the yellow marker";
  if (!mission.active) {
    if (mission.cool <= 0 && P.pos.distanceTo(goal) < 4) startMission();
  } else if (mission.active === "bank") {
    if (mission.step === 0) {
      if (P.pos.distanceTo(goal) < 5 && !P.car) { mission.t += dt; if (stars < 2) { stars = 2; } heat = 20; }
      text = "Cracking the vault (on foot): " + Math.min(100, mission.t * 10 | 0) + "%";
      if (mission.t >= 10) { mission.step = 1; stars = 3; heat = 25; say("GOT IT! Escape to your hideout!"); }
    } else {
      goal = places.start; text = "Get the cash to the hideout";
      if (P.pos.distanceTo(goal) < 5) { endMission(true, 3000); stars = 0; }
    }
  } else if (mission.active === "gang") {
    const left = people.filter(p => p.kind === "thug" && p.hp > 0).length;
    text = "Red Caps left: " + left; if (!left) endMission(true, 1500);
  } else if (mission.active === "steal") {
    const c = mission.car;
    if (c.dead) endMission(false);
    else if (P.car !== c) goal = c.pos;
    else {
      if (mission.step === 0) { mission.step = 1; stars = Math.max(stars, 2); heat = 20; }
      goal = places.start; text = "Deliver the hot car to the hideout";
      if (P.pos.distanceTo(goal) < 6) { endMission(true, 2000); stars = 0; }
    }
  }
  ring.position.set(goal.x, 2.5, goal.z); $("mis").textContent = text; return goal;
}

/* ---------- input ---------- */
const input = { x: 0, y: 0, fire: false, jump: false, run: false }, keys = {};
let camYaw = 0, camPitch = .32, lookIdle = 9, joyId = null, lookId = null, lx = 0, ly = 0;
const audio = () => { ac ||= new (window.AudioContext || window.webkitAudioContext)(); ac.resume(); };
const stick = e => {
  const r = $("joy").getBoundingClientRect();
  let x = (e.clientX - r.left - 65) / 50, y = (e.clientY - r.top - 65) / 50; const l = Math.max(1, Math.hypot(x, y));
  input.x = x / l; input.y = -y / l; $("knob").style.transform = `translate(${x / l * 40}px,${y / l * 40}px)`;
};
$("joy").onpointerdown = e => { audio(); joyId = e.pointerId; $("joy").setPointerCapture(joyId); stick(e); };
$("joy").onpointermove = e => { if (e.pointerId === joyId) stick(e); };
$("joy").onpointerup = $("joy").onpointercancel = () => { joyId = null; input.x = input.y = 0; $("knob").style.transform = ""; };
for (const k of ["fire", "jump", "run", "use", "gun"]) {
  const b = $("b_" + k);
  b.onpointerdown = () => { audio(); if (k === "use") use(); else if (k === "gun") swap(); else input[k] = true; };
  b.onpointerup = b.onpointercancel = b.onpointerleave = () => { input[k] = false; };
}
const cv = renderer.domElement;
cv.onpointerdown = e => { audio(); lookId = e.pointerId; lx = e.clientX; ly = e.clientY; };
cv.onpointermove = e => {
  if (e.pointerId !== lookId) return;
  camYaw -= (e.clientX - lx) * .006; camPitch = clamp(camPitch + (e.clientY - ly) * .004, .05, 1.1); lx = e.clientX; ly = e.clientY; lookIdle = 0;
};
cv.onpointerup = () => { lookId = null; };
addEventListener("keydown", e => { keys[e.code] = true; audio(); if (e.code === "KeyE") use(); if (e.code === "KeyQ") swap(); });
addEventListener("keyup", e => { keys[e.code] = false; });
function swap() {
  do P.gun = (P.gun + 1) % GUNS.length; while (!GUNS[P.gun].owned);
  holdGun();
}
function use() {
  if (P.down > 0) return;
  if (P.car) {
    const c = P.car; P.car = null; P.mesh.visible = true;
    P.pos.set(c.pos.x + Math.cos(c.yaw) * 2.2, 0, c.pos.z - Math.sin(c.yaw) * 2.2); collide(P.pos, .4);
    c.throttle = 0; c.boost = c.hand = false; c.steer = 0; return;
  }
  if (P.pos.distanceTo(places.ammo) < 7) {
    const g = GUNS.find(g => !g.owned);
    if (g && P.money >= g.price) { P.money -= g.price; g.owned = true; g.ammo = g.name === "SMG" ? 240 : 40; P.gun = GUNS.indexOf(g); holdGun(); say("Bought " + g.name); }
    else if (P.money >= 100) { P.money -= 100; GUNS.forEach((g, i) => g.owned && (g.ammo += [60, 150, 24][i])); P.hp = 100; say("Ammo + health -$100"); }
    else say("Not enough cash");
    return;
  }
  const c = cars.filter(c => !c.dead && c.pos.distanceTo(P.pos) < 4.5).sort((a, b) => a.pos.distanceTo(P.pos) - b.pos.distanceTo(P.pos))[0];
  if (!c) return;
  if (c.ai) { crime(c.type === "police" ? 2 : Math.random() < .5 ? 1 : 0); addPerson(c.type === "police" ? "cop" : "civil", c.pos.x + 3, c.pos.z).panic = 8; c.ai = null; }
  P.car = c; P.mesh.visible = c.type === "moto";
}
function shoot() {
  const g = GUNS[P.gun];
  if (P.cool > 0 || g.ammo <= 0 || P.down > 0) return;
  P.cool = g.rate; g.ammo--; sfx(g.name === "Shotgun" ? 160 : 420, .12, "square", .1);
  const look = camera.getWorldDirection(V()); look.y = 0; look.normalize();
  const from = P.pos.clone(); from.y += 1.35;
  // aim assist: nearest target inside a cone in front of the camera
  let best = null, score = .9;
  for (const t of [...people.filter(p => p.hp > 0), ...cars.filter(c => c !== P.car && !c.dead && c.ai?.kind === "police")]) {
    const d = V(t.pos.x - from.x, 0, t.pos.z - from.z), len = d.length();
    if (len > 50 || blocked(from, t.pos)) continue;
    const s = d.normalize().dot(look) - len * .001 - (t.kind === "civil" ? .05 : 0);
    if (s > score) { score = s; best = t; }
  }
  const aim = best ? V(best.pos.x - from.x, 0, best.pos.z - from.z).normalize() : look;
  if (!P.car) { P.yaw = Math.atan2(aim.x, aim.z); P.aimT = .5; }
  for (let i = 0; i < g.pellets; i++) {
    const d = aim.clone().applyAxisAngle(V(0, 1, 0), rand(-g.spread, g.spread));
    let end = from.clone().addScaledVector(d, 50), hit = null, dist = 50;
    for (const t of [...people, ...cars]) {
      if (t === P.car || t.hp <= 0 || t.dead) continue;
      const rel = V(t.pos.x - from.x, 0, t.pos.z - from.z), along = rel.dot(d);
      if (along < 0 || along > dist) continue;
      if (rel.addScaledVector(d, -along).length() < (t.wheels ? t.r : .6)) { hit = t; dist = along; }
    }
    if (hit) {
      end = from.clone().addScaledVector(d, dist);
      if (hit.wheels) { damageCar(hit, g.dmg * .5); boom(end.clone().setY(0), 3, 0xffee88); if (hit.type === "police") crime(2); }
      else {
        knock(hit, d.clone().multiplyScalar(g.pellets > 1 ? 4 : 1.5), 2, g.dmg); boom(end.clone().setY(.4), 2, 0xffee88);
        if (hit.kind !== "thug") crime(hit.kind === "cop" ? 3 : 2);
      }
    }
    tracer(from, end);
  }
  for (const p of people) if (p.kind === "civil" && p.pos.distanceTo(P.pos) < 30) p.panic = 5;
}

/* ---------- main loop ---------- */
function updatePlayer(dt) {
  const ix = clamp(input.x + ((keys.KeyD || keys.ArrowRight) ? 1 : 0) - ((keys.KeyA || keys.ArrowLeft) ? 1 : 0), -1, 1);
  const iy = clamp(input.y + ((keys.KeyW || keys.ArrowUp) ? 1 : 0) - ((keys.KeyS || keys.ArrowDown) ? 1 : 0), -1, 1);
  const run = input.run || keys.ShiftLeft, jump = input.jump || keys.Space;
  P.cool -= dt; P.aimT = (P.aimT || 0) - dt;
  if (input.fire || keys.KeyF) shoot();
  const c = P.car;
  if (c) {
    c.steer += (-ix - c.steer) * Math.min(1, 9 * dt); c.throttle = iy; c.boost = run; c.hand = jump;
    P.pos.copy(c.pos);
    if (c.type === "moto") {                              // rider sits and leans with the bike
      P.mesh.rotation.set(c.pitch + .25, c.yaw, c.roll); P.pos.y += .12;
      P.pos.addScaledVector(V(0, 1, 0), -.05);
      P.limbs.leg_l.rotation.x = P.limbs.leg_r.rotation.x = -1.2; P.limbs.arm_l.rotation.x = P.limbs.arm_r.rotation.x = -1.1;
    }
  } else if (P.down > 0) {
    P.down -= dt; P.vy -= 24 * dt; P.pos.addScaledVector(P.vel, dt); P.pos.y = Math.max(0, P.pos.y + P.vy * dt);
    if (P.pos.y === 0) { P.vy = 0; P.vel.multiplyScalar(Math.exp(-4 * dt)); }
    collide(P.pos, .4); P.mesh.rotation.x += P.pos.y > .1 ? 7 * dt : (-1.55 - P.mesh.rotation.x) * .2;
    if (P.down <= 0) P.mesh.rotation.x = 0;
  } else {
    const mag = Math.min(1, Math.hypot(ix, iy)), speed = mag * (run ? 9 : 5);
    if (mag > .1) {
      const dir = camYaw + Math.atan2(-ix, iy);
      P.yaw = dir; P.pos.x += Math.sin(dir) * speed * dt; P.pos.z += Math.cos(dir) * speed * dt;
    }
    if (jump && P.pos.y === 0) P.vy = 8;
    P.vy -= 24 * dt; P.pos.y = Math.max(0, P.pos.y + P.vy * dt); if (P.pos.y === 0) P.vy = 0;
    collide(P.pos, .4); P.mesh.rotation.set(0, P.yaw, 0); walk(P, speed, dt);
    if (P.aimT > 0 || input.fire) P.limbs.arm_r.rotation.x = -1.5;
    for (const v of cars) {
      const s = v.vel.length();
      if (s > 7 && v.pos.distanceTo(P.pos) < v.r + .6) { P.vel.copy(v.vel).multiplyScalar(.7); P.vy = 3 + s * .2; P.pos.y = .1; P.down = 1.5; hurt(s); }
    }
  }
}
function updateWanted(dt) {
  if (!stars) { heat = 0; return; }
  const seen = people.some(p => p.kind === "cop" && p.hp > 0 && p.pos.distanceTo(P.pos) < 40) ||
    cars.some(c => c.ai?.kind === "police" && c.pos.distanceTo(P.pos) < 45);
  heat -= seen ? 0 : dt;
  if (heat <= 0) { stars--; heat = 8; if (!stars) say("You lost the cops"); }
  copTimer -= dt;
  const units = cars.filter(c => c.ai?.kind === "police").length;
  if (copTimer <= 0 && units < stars + 1) {
    copTimer = 5 - stars * .6;
    const i = clamp(Math.round((P.pos.x + HALF) / CELL), 0, N), z = clamp(P.pos.z + pick([-70, 70]), -HALF, HALF);
    addCar("police", road(i), z, z > P.pos.z ? Math.PI : 0, { kind: "police" });
  }
  for (const c of cars) if (c.ai?.kind === "police" && c.pos.distanceTo(P.pos) < 14 && c.vel.length() < 4 && !c.ai.out && !c.dead) {
    c.ai.out = true; if (people.filter(p => p.kind === "cop").length < stars * 2) addPerson("cop", c.pos.x + 2.5, c.pos.z);
  }
  if (!P.car && P.down <= 0 && stars === 1 && people.some(p => p.kind === "cop" && !p.down && p.pos.distanceTo(P.pos) < 1.8)) respawn("BUSTED");
}
const map = $("map").getContext("2d");
function drawMap(goal) {
  map.clearRect(0, 0, 120, 120); map.save(); map.translate(60, 60); map.rotate(camYaw - Math.PI); map.scale(-1, 1);
  map.rotate(0); map.restore();
  const s = .5, dot = (p, color, r = 3) => {
    const dx = p.x - P.pos.x, dz = p.z - P.pos.z, sn = Math.sin(camYaw), cs = Math.cos(camYaw);
    let u = (-dx * cs + dz * sn) * s, v = -(dx * sn + dz * cs) * s; const l = Math.hypot(u, v);
    if (l > 55) { u *= 55 / l; v *= 55 / l; }
    map.fillStyle = color; map.fillRect(60 + u - r / 2, 60 + v - r / 2, r, r);
  };
  for (let i = 0; i <= N; i++) for (let k = -HALF; k <= HALF; k += 8)
    for (const p of [{ x: road(i), z: k }, { x: k, z: road(i) }]) if (Math.hypot(p.x - P.pos.x, p.z - P.pos.z) < 105) dot(p, "#888", 3);
  for (const c of cars) if (c.ai?.kind === "police") dot(c.pos, "#38f", 6);
  for (const p of people) if (p.kind === "thug") dot(p.pos, "#f33", 5);
  dot(places.ammo, "#3f6", 7); dot(goal, "#fd3", 8); dot(P.pos, "#fff", 6);
}
function step(dt) {
  updatePlayer(dt);
  for (const c of [...cars]) { if (c.ai && !c.dead) think(c, dt); else if (c !== P.car) { c.throttle = 0; c.steer = 0; } drive(c, dt); }
  bumpCars();
  for (const c of cars) if (c.ai?.kind === "police" && c.pos.distanceTo(P.pos) > 140) { scene.remove(c.mesh); cars.splice(cars.indexOf(c), 1); break; }
  for (const p of [...people]) updatePerson(p, dt);
  for (const p of people) if (p.kind === "cop" && !stars && p.pos.distanceTo(P.pos) > 40) { scene.remove(p.mesh); people.splice(people.indexOf(p), 1); break; }
  updateWanted(dt);
  for (let i = fx.length - 1; i >= 0; i--) {
    const e = fx[i]; e.t -= dt;
    if (e.v) { e.v.y -= 20 * dt; e.o.position.addScaledVector(e.v, dt); if (e.o.position.y < .1) e.v.set(0, 0, 0); }
    if (e.t <= 0) { scene.remove(e.o); if (!e.v) e.o.geometry.dispose(); e.o.material.dispose(); fx.splice(i, 1); }
  }
}
function cameraUpdate(dt) {
  lookIdle += dt;
  const c = P.car;
  if (c && lookIdle > 1.5 && c.vel.length() > 2) camYaw += wrap(c.yaw - camYaw) * Math.min(1, 3 * dt);
  const speed = c ? c.vel.length() : 0, dist = c ? 8 + speed * .08 : 5.5;
  const target = P.pos.clone().add(V(0, c ? 1.6 : 1.7, 0));
  const off = V(-Math.sin(camYaw) * Math.cos(camPitch), Math.sin(camPitch), -Math.cos(camYaw) * Math.cos(camPitch));
  let d = dist;
  for (let t = 1; t <= dist; t += .5) {
    const x = target.x + off.x * t, z = target.z + off.z * t;
    if (target.y + off.y * t < 30 && solids.some(s => x > s[0] + 1 && x < s[1] - 1 && z > s[2] + 1 && z < s[3] - 1)) { d = t; break; }
  }
  camera.position.copy(target).addScaledVector(off, d); camera.lookAt(target.x, target.y + .4, target.z);
  camera.fov = 65 + Math.min(14, speed * .3); camera.updateProjectionMatrix();
}
for (let i = 0; i < 16; i++) spawnTraffic();
addCar("moto", places.start.x + 2.5, places.start.z + 1, 0); addCar("sport", places.start.x - 6, places.start.z + 4, 0);
for (let i = 0; i < 24; i++) spawnCivil();
say("VILLE CHAUDE\nYour bike is right here. Press CAR / USE.", 5);
let last = performance.now();
function frame(now) {
  const dt = Math.min(.05, (now - last) / 1000); last = now;
  step(dt); const goal = updateMission(dt); cameraUpdate(dt);
  if ((msgT -= dt) <= 0) $("msg").textContent = "";
  if (P.pos.distanceTo(places.ammo) < 7 && !P.car) $("msg").textContent = "GUN SHOP: press USE to buy";
  const g = GUNS[P.gun];
  $("money").textContent = "$" + P.money; $("hp").textContent = "♥ " + Math.max(0, P.hp | 0);
  $("stars").textContent = "★".repeat(stars) + "☆".repeat(5 - stars);
  $("wpn").textContent = g.name + " " + g.ammo;
  $("spd").textContent = P.car ? (P.car.vel.length() * 3.6 | 0) + " km/h · car " + Math.max(0, P.car.hp | 0) : "";
  $("cross").style.display = P.car ? "none" : "";
  drawMap(goal); renderer.render(scene, camera); requestAnimationFrame(frame);
}
requestAnimationFrame(frame);
window.G = { P, cars, people, use, step, places, input, crime, get stars() { return stars; } };

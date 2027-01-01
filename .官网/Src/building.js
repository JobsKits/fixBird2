import * as THREE from "three";
import { RoundedBoxGeometry } from "three/addons/geometries/RoundedBoxGeometry.js";
import { mergeGeometries } from "three/addons/utils/BufferGeometryUtils.js";

const white = 0xf4f8fc, trim = 0xd5e2ed, steel = 0x8da7bc, iron = 0x354f68;
const shadow = 0x152e47, ink = 0x0b2338, orange = 0xff6617, amber = 0xffa637;
const panes = [0x21557a, 0x28698a, 0x245672, 0x407e99, 0x317599];

export function createBuilding() {
  const group = new THREE.Group();
  const fans = [];
  const shell = [];
  const vector = (...xyz) => new THREE.Vector3(...xyz);
  const horizontal = Math.PI / 2;

  // Bake the separate building components into one vertex-coloured shell.
  function add(geometry, color, x, y, z) {
    const g = geometry.index ? geometry.toNonIndexed() : geometry;
    g.deleteAttribute("uv");
    const c = new THREE.Color(color);
    const rgb = new Float32Array(g.attributes.position.count * 3);
    for (let i = 0; i < rgb.length; i += 3) c.toArray(rgb, i);
    g.setAttribute("color", new THREE.BufferAttribute(rgb, 3));
    shell.push(g.translate(x, y, z));
  }

  function box(color, x, y, z, w, h, d, r = 0, angle = 0) {
    const geometry = r ? new RoundedBoxGeometry(w, h, d, 1, r) : new THREE.BoxGeometry(w, h, d);
    if (angle) geometry.rotateX(angle);
    add(geometry, color, x, y, z);
  }

  function drum(color, x, y, z, r, h, angle = 0, sides = 24) {
    const geometry = new THREE.CylinderGeometry(r, r, h, sides);
    if (angle) geometry.rotateX(angle);
    add(geometry, color, x, y, z);
  }

  function pipe(color, radius, ...points) {
    const path = new THREE.CurvePath();
    let start = vector(...points[0]);
    for (let i = 1; i < points.length; i++) {
      const end = vector(...points[i]);
      if (i === points.length - 1) {
        path.add(new THREE.LineCurve3(start, end));
      } else {
        const next = vector(...points[i + 1]);
        const bevel = Math.min(start.distanceTo(end) * .45, next.distanceTo(end) * .45, radius * 2.5);
        const a = end.clone().lerp(start, bevel / end.distanceTo(start));
        const b = end.clone().lerp(next, bevel / end.distanceTo(next));
        path.add(new THREE.LineCurve3(start, a));
        path.add(new THREE.QuadraticBezierCurve3(a, end, b));
        start = b;
      }
    }
    add(new THREE.TubeGeometry(path, points.length === 2 ? 1 : points.length * 15, radius, 10), color, 0, 0, 0);
  }

  // Site, pavers, inset driveway and pedestrian crossing.
  box(iron, 0, .095, 0, 7.17, .19, 6.04, .09);
  box(steel, 0, .195, 0, 7.27, .12, 6.14, .055);
  box(trim, 0, .31, 0, 7.36, .17, 6.23, .065);
  box(0x768da2, 0, .396, 2.22, 7.26, .025, 1.63);
  box(white, 0, .42, -.68, 7.24, .067, 4.64, .024);
  for (let x = -3.4; x <= 3.5; x += .45) box(white, x, .41, 2.88, .265, .009, .033);
  for (let i = 0; i < 6; i++) box(trim, -1.33, .412, 1.72 + i * .195, .92, .01, .084);
  for (const side of [-1, 1]) {
    box(trim, side * 3.18, .46, -.73, .7, .042, 4.45);
    for (let i = 0; i < 9; i++) box(steel, side * 3.18, .482, -2.72 + i * .52, .67, .005, .01);
  }

  // Storeys and curtain walls. Recess the dark panes behind the pale projecting lintels.
  const cx = -.32, cz = -.58;
  box(iron, cx, .56, cz, 4.78, .22, 3.66, .05);
  // Open the front elevation so the visitor can trace the services between floors.
  const cyan = 0x39cad7;
  box(ink,cx,2.42,-1.37,4.57,3.72,1.89);
  box(shadow,cx,2.42,-.398,4.57,3.72,.1);
  for (const x of [-2.5,1.859]) box(iron,x,2.43,.346,.18,3.71,1.68);
  for (const x of [-2.14,-1.96,-1.78]) {
    const col = x === -1.96 ? orange : cyan;
    pipe(col,.064,[x,.67,.01],[x,4.29,.01]);
    for (const y of [1.39,2.56,3.78]) drum(steel,x,y,.01,.082,.085);
  }
  function gauge(x,y,z,r) {
    drum(iron,x,y,z,r,.077,horizontal);
    drum(white,x,y,z+.046,r*.82,.025,horizontal);
    pipe(orange,.017,[x,y,z+.069],[x+.39*r,y+.48*r,z+.069]);
  }
  // The pump skid, switchboard and exposed ductwork share a vertical riser.
  for (const x of [-.24,.51,1.26]) {
    drum(cyan,x,1.035,.57,.274,.689);
    drum(steel,x,1.39,.57,.289,.071);
    drum(ink,x,.724,.57,.286,.073);
    gauge(x,1.121,.838,.123);
    pipe(orange,.047,[x,1.39,.57],[x,1.552,.57],[1.93,1.552,.57]);
  }
  for (let i=0;i<4;i++) {
    const x = -1.44+i*.825;
    box(steel,x,2.29,.358,.721,.886,.784,.048);
    box(white,x,2.286,.77,.69,.81,.052,.019);
    box(ink,x,2.395,.806,.517,.226,.052,.013);
    for(let j=0;j<3;j++) drum(j===1?amber:cyan,x-.154+j*.154,2.396,.84,.044,.034,horizontal);
    for(let j=0;j<4;j++) box(iron,x,2.044+j*.055,.808,.371,.024,.031);
  }
  for(const y of [3.32,3.62]) {
    pipe(y>3.4?cyan:orange,.096,[-2.15,y,.44],[1.98,y,.44]);
    for(const x of [-1.47,-.28,1.0]) {
      add(new THREE.CylinderGeometry(.13,.13,.098,16).rotateZ(horizontal),steel,x,y,.44);
    }
  }
  for(const x of [-1.14,.585]) {
    gauge(x,3.56,.92,.198);
    add(new THREE.TorusGeometry(.189,.039,10,32),orange,x+.484,3.39,.73);
    for (let i=0;i<3;i++) add(new THREE.BoxGeometry(.34,.031,.046).rotateZ(i*Math.PI/3),orange,x+.484,3.39,.73);
  }
  for(const y of [2.939,4.171]) box(0xffcb67,cx,y,.905,4.36,.045,.075);

  for (let level = 0; level < 3; level++) {
    const y = .63 + level * 1.21;
    for (const side of [-1,1]) {
      const z = cz + side * 1.744;
      for (let i = 0; i < 10 && side < 0; i++) {
        const x = cx + (i - 4.5) * .45;
        const glass = panes[(i + level * 2) % panes.length];
        box(glass, x, y + .5, z, .429, .919, .03);
        box(0x5e96ad, x, y + .813, z + side * .018, .418, .217, .009);
        box(shadow, x, y + .738, z + side * .04, .445, .035, .035);
        box(iron, x, y + .076, z + side * .022, .436, .073, .055);
        if (i % 3 === 0) box(white, x - .217, y + .48, z + side * .048, .083, .98, .135);
      }
      for (let i = 0; i < 6; i++) {
        const x = cx + side * 2.295;
        box(panes[(2 * i + level) % panes.length], x, y + .495, cz - 1.4 + i * .56, .03, .91, .517);
        box(steel, x + side * .029, y + .5, cz - 1.66 + i * .56, .09, .96, .035);
      }
    }
    box(steel, cx, y + .97, cz, 4.77, .09, 3.7);
    box(white, cx, y + 1.08, cz, 4.95, .24, 3.84, .042);
    box(trim, cx, y + 1.216, cz, 4.86, .04, 3.77);
  }
  for (const x of [-2.59, 1.95]) {
    for (const z of [-2.31,1.15]) box(white, x, 2.395, z, .251, 3.79, .29, .04);
  }

  // Entrance vestibule with a cantilevered orange canopy and wide access steps.
  box(shadow, -1.32, 1.015, 1.235, 1.36, .998, .24);
  for (const x of [-1.566,-1.074]) {
    box(0x337391, x, 1.009, 1.37, .462, .885, .04);
    box(0x87b6cb, x, 1.258, 1.398, .462, .348, .015);
    box(white, x + (x < -1.32 ? .15 : -.15), .967, 1.426, .026, .312, .04);
  }
  box(orange, -1.32, 1.65, 1.44, 1.84, .164, .8, .042);
  box(iron, -1.32, 1.535, 1.425, 1.71, .084, .71);
  box(white, -1.32, .489, 1.545, 1.67, .111, .512, .03);
  box(trim, -1.32, .549, 1.458, 1.45, .069, .34);
  for (const x of [-2.074,-.566]) {
    box(white, x, 1.026, 1.619, .102, 1.043, .092, .018);
    box(orange, x, .695, 1.619, .11, .244, .103);
  }
  for (const y of [1.836,3.046]) {
    pipe(orange,.028,[-2.566,y+.337,1.22],[1.924,y+.337,1.22]);
    for (let i=0;i<=10;i++) drum(steel,-2.55+i*.445,y+.169,1.22,.018,.343);
  }
  for (const x of [-2.91,-2.62,-2.33]) {
    drum(white,x,.57,2.13,.076,.34);
    drum(orange,x,.52,2.13,.092,.108);
    drum(orange,x,.716,2.13,.082,.071);
    box(iron,x,.433,2.13,.222,.049,.222);
  }

  // Parapet, duct bank, air-handling units.
  box(steel, cx, 4.295, cz, 4.66, .085, 3.51);
  for (const z of [1.275,-2.435]) box(white, cx, 4.364, z, 4.92, .186, .143, .03);
  for (const x of [-2.7,2.06]) box(white, x, 4.36, cz, .138, .19, 3.72, .031);
  const coolingStart = shell.length;
  box(iron, -.982, 4.411, -.12, 2.54, .166, 1.35, .04);
  box(white, -.982, 4.749, -.12, 2.492, .59, 1.292, .061);
  for (const x of [-1.58, -.384]) {
    box(shadow, x, 4.73, .538, 1.08, .383, .04, .019);
    for (let i = 0; i < 6; i++) box(steel, x, 4.577 + i * .059, .572, 1.01, .028, .044);
    drum(steel, x, 5.076, -.12, .538, .119, 0, 40);
    drum(ink, x, 5.128, -.12, .468, .041, 0, 40);
    drum(orange, x, 5.199, -.12, .095, .072);
    const rotor = new THREE.Group();
    rotor.position.set(x, 5.164, -.12);
    const blades = [];
    for (let i = 0; i < 7; i++) {
      blades.push(new THREE.BoxGeometry(.119,.017,.34).rotateY(.275).translate(.038,0,.252).rotateY(i * Math.PI * 2/7));
    }
    rotor.add(new THREE.Mesh(mergeGeometries(blades),new THREE.MeshStandardMaterial({ color:steel })));
    group.add(rotor);
    fans.push(rotor);
    for (const r of [.25,.39,.47]) add(new THREE.TorusGeometry(r,.009,6,36).rotateX(horizontal),iron,x,5.201,-.12);
  }
  box(iron, -1.235, 4.534, -1.591, 1.98, .32, .7, .035);
  for (let i = 0; i < 5; i++) box(trim, -2.018 + .39 * i, 4.59, -1.58, .355, .37, .771, .03);
  for (const x of [-1.95,-.47]) box(steel, x, 4.537, -.987, .395, .257, .62, .04);

  const cooling = new THREE.Group();
  const unit = new THREE.Mesh(mergeGeometries(shell.splice(coolingStart)),
    new THREE.MeshStandardMaterial({ vertexColors:true, roughness:.42, metalness:.16 }));
  unit.castShadow = unit.receiveShadow = true;
  cooling.add(unit, ...fans);
  group.add(cooling);
  for (const x of [-1.58,-.384]) drum(iron,x,4.396,-.12,.41,.19);

  // Rooftop tank, inspection hatch and pressure lines.
  for (const [y, radius, height, color] of [[4.415,.7,.184,iron],[4.915,.609,.941,trim],
    [4.61,.63,.07,steel],[5.215,.632,.081,orange],[5.369,.64,.105,white],
    [5.455,.276,.092,iron],[5.507,.225,.029,steel]]) drum(color,1.106,y,-1.454,radius,height,0,40);
  for (let i = 0; i < 3; i++) {
    const z = .802 - .328 * i;
    const x = 2.325 + i * .154;
    const color = [orange,white,orange][i];
    const y = 4.585 + i * .15;
    pipe(color, .078, [1.08,y,-1.28],[1.08,y,z],[x,y,z],[x,.782,z],[1.85,.782,z]);
    for (const bandY of [1.06,2.202,3.5,4.063]) drum(iron,x,bandY,z,.093,.08);
    for (const bandX of [1.324,1.836]) {
      add(new THREE.CylinderGeometry(.1,.1,.091,14).rotateZ(horizontal),iron,bandX,y,z);
    }
  }
  for (let i = 0; i < 5; i++) {
    const z = -2.34 + i * .797;
    pipe(orange,.024,[-2.68,4.438,z],[-2.68,4.858,z]);
  }
  for (const y of [4.65,4.855]) {
    pipe(orange,.024,[-2.68,y,.848],[-2.68,y,-2.34],[1.937,y,-2.34]);
  }
  for (let i = 0; i < 6; i++) pipe(orange,.024,[-2.125 + i * .811,4.434,-2.34],[-2.125 + i * .811,4.854,-2.34]);

  // External stair and three grated landings.
  for (let i = 0; i < 3; i++) {
    const y = .591 + 1.213 * i;
    const direction = i % 2 ? -1 : 1;
    const z0 = direction > 0 ? -1.967 : -.626;
    box(iron, 2.392, y, z0, .735, .098, .622);
    box(steel, 2.392, y + .075, z0, .737, .053, .613);
    for (let j = 0; j < 8; j++) {
      const z = z0 + direction * (.182 + j * .148);
      box(steel, 2.396, y + .187 + j * .135, z, .561, .083, .158);
      if (j % 3 === 0) drum(orange, 2.688, y + .414 + j * .135, z, .022, .482, 0, 8);
    }
    pipe(orange,.028,[2.688,y + .605,z0 + direction * .128],[2.688,y + 1.782,z0 + direction * 1.423]);
    pipe(iron,.046,[2.655,y + .091,z0 + direction * .159],[2.655,y + 1.179,z0 + direction * 1.35]);
  }
  box(steel,2.392,4.274,-.626,.737,.105,.613);
  box(iron,2.709,2.396,-.337,.074,3.857,.074);
  box(iron,2.709,1.769,-2.232,.074,2.623,.074);
  for (let i = 0; i < 4; i++) {
    const y = .591 + 1.213 * i;
    const direction = i % 2 ? -1 : 1;
    const z = (i % 2 ? -.626 : -1.967) - direction * .265;
    pipe(orange,.025,[2.112,y + .588,z],[2.688,y + .588,z],[2.688,y + .588,z + direction * .41]);
    for (const x of [2.112,2.688]) drum(orange,x,y + .305,z,.025,.573,0,8);
  }

  // Service van parked on the apron. The cab faces the crossing.
  const vx = 1.44, vz = 2.149;
  box(ink, vx, .573, vz, 1.93, .15, .817, .05);
  box(orange, vx, .752, vz, 2.067, .325, .876, .09);
  box(white, vx + .354, 1.055, vz, 1.388, .592, .887, .074);
  box(ink, vx - .598, 1.019, vz, .582, .439, .828, .082);
  box(white, vx - .57, 1.264, vz, .538, .088, .855, .038);
  box(orange, vx - .91, .879, vz, .292, .205, .831, .058);
  box(0x275470, vx - .875, 1.082, vz, .051, .327, .696, .017);
  box(shadow, vx - 1.048, .738, vz, .068, .159, .382, .02);
  box(iron, vx - 1.052, .593, vz, .104, .101, .855, .026);
  for (const x of [vx - .667, vx + .675]) {
    box(iron, x, .583, vz, .348, .218, .905, .056);
    for (const side of [-1,1]) {
      drum(ink, x, .59, vz + side * .426, .18, .13, horizontal);
      drum(steel, x, .59, vz + side * .49, .104, .025, horizontal);
      drum(iron, x, .59, vz + side * .506, .066, .02, horizontal);
    }
  }
  for (const side of [-1,1]) {
    box(0xffefa8, vx - 1.047, .827, vz + side * .296, .038, .096, .167, .024);
    box(0x2c627e, vx - .593, 1.086, vz + side * .41, .421, .257, .036, .015);
    box(iron, vx - .707, 1.014, vz + side * .479, .126, .088, .13, .025);
    box(orange, vx + .317, .894, vz + side * .446, 1.293, .092, .023);
    box(0xdf4026, vx + 1.039, .907, vz + side * .35, .036, .245, .092, .018);
    box(orange, vx + .151, 1.458, vz + side * .158, 1.41, .059, .046, .013);
  }
  for (const x of [vx - .269,vx + .704]) box(iron, x, 1.388, vz, .103, .093, .926, .023);
  for (let i = 0; i < 7; i++) box(steel,vx - .456 + i * .198,1.457,vz,.04,.038,.34);
  box(amber, vx - .491, 1.348, vz, .157, .104, .501, .031);

  // Raised planters with layered foliage. Different crown scales break up the silhouette.
  function tree(x, z, base, scale) {
    box(white, x, base + .114, z, .602, .227, .584, .068);
    box(0x327866, x, base + .226, z, .516, .095, .518, .045);
    drum(0x84634a, x, base + .576, z, .059, .811);
    for (const [dx,dy,dz,r,color] of [
      [-.133,1.035,.02,.285,0x267267],[.133,1.114,.077,.261,0x2b8a78],
      [-.013,1.385,-.042,.294,0x52ad85],[.068,1.568,.021,.18,0x71bc91],
    ]) {
      const crown = new THREE.IcosahedronGeometry(r * scale, 2).scale(1,1.341,1);
      add(crown, color, x + dx * scale, base + .608 + (dy - .608) * scale, z + dz * scale);
    }
  }
  tree(-3.063, 1.621, .409, 1.096);
  tree(-3.126, .351, .453, .863);
  tree(3.068, -1.998, .469, 1.207);
  tree(3.078, 1.235, .454, .752);
  for (const x of [-2.553,-.105,2.866]) {
    drum(iron, x, .588, 1.628, .061, .354);
    drum(amber, x, .723, 1.628, .065, .068);
  }
  for (const x of [-3.114,3.197]) {
    drum(iron, x, 1.229, -.55, .039, 1.513);
    drum(steel, x, .603, -.55, .076, .284);
    box(iron, x, 1.989, -.412, .118, .077, .412, .026);
    box(0xfff2c1, x, 1.945, -.291, .111, .023, .172);
  }

  const mesh = new THREE.Mesh(mergeGeometries(shell), new THREE.MeshStandardMaterial({
    vertexColors: true, roughness: .51, metalness: .085,
  }));
  mesh.castShadow = mesh.receiveShadow = true;
  group.add(mesh);

  const anchors = [vector(-1.07,5.293,-.12),vector(2.637,3.267,.483),vector(vx,1.53,vz)];
  const route = new THREE.CatmullRomCurve3([
    vector(2.31,4.36,.923),vector(2.31,3.13,.923),vector(2.31,1.61,.923),
    vector(1.77,1.552,.683),vector(.503,1.552,.683),vector(.51,1.27,.823)
  ]);
  const pulses = Array.from({length:6}, () => {
    const bead = new THREE.Mesh(new THREE.SphereGeometry(.07,16,12),new THREE.MeshBasicMaterial({color:0x85fffb}));
    group.add(bead);
    return bead;
  });
  const workLight = new THREE.PointLight(0xffa538,0,2.2);
  workLight.position.set(vx-.47,1.56,vz);
  group.add(workLight);
  const ticket = new THREE.Group();
  function badgePart(color,x,y,w,h,angle) {
    const item = new THREE.Mesh(new RoundedBoxGeometry(w,h,.075,2,.034),new THREE.MeshStandardMaterial({color}));
    item.position.set(x,y,.09);
    item.rotation.z = angle;
    ticket.add(item);
  }
  const seal = new THREE.Mesh(new THREE.CylinderGeometry(.396,.396,.108,44),new THREE.MeshStandardMaterial({color:0x00806e}));
  seal.rotation.x=horizontal;
  ticket.add(seal);
  badgePart(white,-.093,-.038,.247,.084,-.79);
  badgePart(white,.083,.021,.409,.084,.86);
  ticket.position.set(vx+.737,1.928,vz);
  group.add(ticket);
  return {
    group,
    anchors,
    update(seconds,selected,blend) {
      cooling.position.y += ((selected===0 ? .84 : 0)-cooling.position.y)*blend;
      anchors[0].y = 5.293+cooling.position.y;
      for (const fan of fans) fan.rotation.y = seconds * 1.2;
      pulses.forEach((bead,i)=>{
        bead.visible = selected===1;
        if (bead.visible) route.getPointAt((i/6+seconds*.25)%1,bead.position);
      });
      ticket.visible = selected===2;
      workLight.intensity = selected===2 ? 3 : 0;
    },
  };
}

import * as THREE from "three";
import { createBuilding } from "./building.js";

const display = document.querySelector(".building");
const canvas = display.querySelector("canvas");
const markers = [...display.querySelectorAll(".marker")];
const details = display.querySelector(".equipment");
const motion = matchMedia("(prefers-reduced-motion: reduce)");

function mount(context) {
  const renderer = new THREE.WebGLRenderer({ canvas, context, antialias: true, alpha: true });
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  const scene = new THREE.Scene();
  const camera = new THREE.OrthographicCamera(-5, 5, 5, -5, .1, 80);
  camera.position.set(7, 7.7, 10);
  camera.lookAt(0, 2.28, 0);
  camera.updateMatrixWorld();
  scene.add(new THREE.HemisphereLight(0xedf9ff, 0xc4def6, 1.94));
  const sun = new THREE.DirectionalLight(0xfff3e1, 2.15);
  sun.position.set(-4, 9, 7);
  sun.castShadow = true;
  sun.shadow.mapSize.set(2048, 2048);
  Object.assign(sun.shadow.camera, { left:-7, right:7, top:8, bottom:-7, near:1, far:32 });
  sun.shadow.normalBias = .012;
  scene.add(sun);
  const { group, anchors, update } = createBuilding();
  scene.add(group);
  const floor = new THREE.Mesh(new THREE.PlaneGeometry(40,40),
    new THREE.ShadowMaterial({ color:0x315581, opacity:.16, transparent:true }));
  floor.rotation.x = -Math.PI/2;
  floor.position.y = -.015;
  floor.receiveShadow = true;
  scene.add(floor);
  const spot = new THREE.Vector3();
  let target = 0;
  let width, height, drag, frame, time = 0, last = 0;
  let visible = true, available = true, selected = -1;

  function draw() {
    if (!frame && available && visible && !document.hidden) frame = requestAnimationFrame(render);
  }
  function resize() {
    width = display.clientWidth;
    height = display.clientHeight;
    if (!width || !height) return;
    const unit = Math.min(width/10.8, height/9.45);
    camera.left = -width/(2*unit);
    camera.right = -camera.left;
    camera.bottom = -height/(2*unit);
    camera.top = -camera.bottom;
    camera.updateProjectionMatrix();
    renderer.setPixelRatio(Math.min(devicePixelRatio, 2, Math.sqrt(2100000/(width*height))));
    renderer.setSize(width,height,false);
    draw();
  }
  function render(now) {
    frame = null;
    if (!visible || !available || document.hidden) return;
    const dt = Math.min(.05,(now-last)/1000);
    last = now;
    if (!motion.matches) time += dt;
    group.rotation.y += (target-group.rotation.y) * (motion.matches || drag ? 1 : 1-Math.exp(-dt*8));
    update(time,selected,motion.matches ? 1 : 1-Math.exp(-dt*8));
    renderer.render(scene,camera);
    markers.forEach((marker,i) => {
      spot.copy(anchors[i]).applyMatrix4(group.matrixWorld).project(camera);
      marker.style.transform = `translate(${(spot.x+1)*width/2}px,${(1-spot.y)*height/2}px) translate(-50%,-50%)`;
    });
    if (!motion.matches || Math.abs(target-group.rotation.y) > .001) draw();
  }
  function select(i) {
    selected = i;
    markers.forEach((marker,n) => marker.setAttribute("aria-expanded", String(n === i)));
    details.hidden = i < 0;
    if (i < 0) { draw(); return; }
    details.querySelector("strong").textContent = markers[i].getAttribute("aria-label");
    details.querySelector("p").textContent = markers[i].dataset.detail;
    const angle = [-.14,-.57,.57][i];
    target = angle + Math.round((target-angle)/(2*Math.PI))*2*Math.PI;
    draw();
  }
  markers.forEach((marker,i) => marker.onclick = () => select(i === selected ? -1 : i));
  function close() {
    markers[selected]?.focus({preventScroll:true});
    select(-1);
  }
  details.querySelector("button").onclick = close;
  display.addEventListener("keydown", e => {
    if (e.key === "Escape" && selected >= 0) close();
    if (e.target !== canvas) return;
    if (e.key === "ArrowLeft" || e.key === "ArrowRight") {
      target += e.key === "ArrowRight" ? .35 : -.35;
    } else if (e.key === "Home") {
      target = Math.round(target/(Math.PI*2))*Math.PI*2;
    } else return;
    e.preventDefault();
    select(-1);
    draw();
  });
  canvas.addEventListener("pointerdown", e => {
    if (e.button || !e.isPrimary) return;
    canvas.setPointerCapture(e.pointerId);
    drag = { id:e.pointerId, x:e.clientX, angle:group.rotation.y };
    select(-1);
  });
  canvas.addEventListener("pointermove", e => {
    if (e.pointerId !== drag?.id) return;
    target = drag.angle + (e.clientX-drag.x)*5/width;
    draw();
  });
  canvas.addEventListener("lostpointercapture", () => { drag = null; });
  canvas.addEventListener("webglcontextlost", event => {
    event.preventDefault();
    available = false;
    select(-1);
    display.classList.remove("live");
  });
  canvas.addEventListener("webglcontextrestored", () => {
    available = true;
    display.classList.add("live");
    resize();
  });
  new ResizeObserver(resize).observe(display);
  new IntersectionObserver(([e]) => {
    visible = e.isIntersecting;
    draw();
  }).observe(display);
  document.addEventListener("visibilitychange", draw);
  motion.addEventListener("change",draw);
  display.classList.add("live");
  resize();
}

const context = canvas.getContext("webgl2", { alpha:true, antialias:true });
if (context) mount(context);

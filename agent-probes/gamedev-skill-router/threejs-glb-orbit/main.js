// Routed by gamedev-router -> threejs-scene-setup + threejs-gltf-loading.
// Local vendor is three.js r180 (upstream skill baseline is r187).
import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';

const canvas = document.querySelector('#scene');
const renderer = new THREE.WebGLRenderer({ canvas, antialias: true });
renderer.setPixelRatio(Math.min(window.devicePixelRatio, 1.5));
renderer.setSize(window.innerWidth, window.innerHeight);
renderer.outputColorSpace = THREE.SRGBColorSpace;
renderer.toneMapping = THREE.ACESFilmicToneMapping;

const scene = new THREE.Scene();
scene.background = new THREE.Color(0x0e1720);

const camera = new THREE.PerspectiveCamera(50, window.innerWidth / window.innerHeight, 0.1, 100);
camera.position.set(2.2, 1.6, 3.2);
camera.lookAt(0, 0, 0);

scene.add(new THREE.HemisphereLight(0xbfe9ff, 0x1b2a32, 2.2));
const sun = new THREE.DirectionalLight(0xffe2b0, 2.4);
sun.position.set(3, 5, 2);
scene.add(sun);

const ground = new THREE.Mesh(
  new THREE.CircleGeometry(3, 64),
  new THREE.MeshStandardMaterial({ color: 0x17343b, roughness: 0.85 })
);
ground.rotation.x = -Math.PI / 2;
ground.position.y = -0.5;
scene.add(ground);

const controls = new OrbitControls(camera, renderer.domElement);
controls.enableDamping = true;
controls.target.set(0, 0, 0);

const timer = new THREE.Timer();
timer.connect(document);

window.__probeReady = false;
window.__probeMeshes = 0;
window.__probeClips = 0;
window.__probeError = null;

const loader = new GLTFLoader();
loader.load(
  './assets/probe-cube.glb',
  (gltf) => {
    scene.add(gltf.scene);
    gltf.scene.traverse((object) => {
      if (object.isMesh) window.__probeMeshes += 1;
    });
    window.__probeClips = gltf.animations.length;
    window.__probeReady = true;
  },
  undefined,
  (error) => {
    window.__probeError = String(error);
    console.error('GLB load failed', error);
  }
);

window.addEventListener('resize', () => {
  camera.aspect = window.innerWidth / window.innerHeight;
  camera.updateProjectionMatrix();
  renderer.setSize(window.innerWidth, window.innerHeight);
});

renderer.setAnimationLoop(() => {
  timer.update();
  controls.update();
  renderer.render(scene, camera);
});

Object.assign(window, { renderer, scene, camera, controls });

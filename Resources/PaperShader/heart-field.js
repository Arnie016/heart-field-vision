import {
  ShaderFitOptions,
  ShaderMount,
  getShaderColorFromString,
  meshGradientFragmentShader
} from "./vendor/paper-shaders/index.js";

const element = document.querySelector("#paperShader");
const stage = document.querySelector("#stage");
const focus = document.querySelector("#focus");
const flow = document.querySelector("#flow");

let settings = {
  colors: ["#030712", "#142a70", "#6f28a8", "#d92043", "#ff5261"],
  speed: 0.72,
  distortion: 0.52,
  swirl: 0.62,
  grain: 0.10,
  flow: 1,
  stenosis: 0,
  stage: "ORIENT",
  focus: "WHOLE HEART"
};

let mount;

function boot() {
  mount = new ShaderMount(
    element,
    meshGradientFragmentShader,
    {
      u_fit: ShaderFitOptions.cover,
      u_scale: 1.22,
      u_rotation: -9,
      u_offsetX: 0,
      u_offsetY: 0,
      u_originX: 0.5,
      u_originY: 0.48,
      u_worldWidth: 0,
      u_worldHeight: 0,
      u_colors: settings.colors.map(getShaderColorFromString),
      u_colorsCount: settings.colors.length,
      u_distortion: settings.distortion,
      u_swirl: settings.swirl,
      u_grainMixer: settings.grain,
      u_grainOverlay: settings.grain * .35
    },
    { alpha: true, antialias: true },
    settings.speed,
    240.0,
    1,
    1920 * 1080 * 2
  );
}

function renderState() {
  document.documentElement.style.setProperty("--flow", settings.flow);
  document.documentElement.style.setProperty("--stenosis", settings.stenosis);
  document.body.dataset.stenosis = settings.stenosis > 0.3 ? "true" : "false";
  stage.textContent = settings.stage;
  focus.textContent = settings.focus;
  flow.textContent = Math.round(settings.flow * 100);

  if (!mount) return;
  mount.setSpeed(settings.speed);
  mount.setUniforms({
    u_colors: settings.colors.map(getShaderColorFromString),
    u_colorsCount: settings.colors.length,
    u_distortion: settings.distortion,
    u_swirl: settings.swirl,
    u_grainMixer: settings.grain,
    u_grainOverlay: settings.grain * .35,
    u_scale: 1.12 + settings.stenosis * .26
  });
}

window.heartFieldUpdate = function heartFieldUpdate(next) {
  settings = { ...settings, ...next };
  renderState();
};

try {
  boot();
  renderState();
} catch (error) {
  console.error("Heart Field Paper Shader failed", error);
  element.style.background = "radial-gradient(circle at 42% 50%, #d92043, #3c176b 38%, #071128 75%)";
}

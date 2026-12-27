// Bundles the game, Three.js and the Blender models into ONE offline index.html.
import * as esbuild from "esbuild";
import fs from "fs";
const models = {};
for (const f of fs.readdirSync("models")) models[f.replace(".glb", "")] = fs.readFileSync("models/" + f).toString("base64");
const r = await esbuild.build({ entryPoints: ["src/main.js"], bundle: true, minify: true, format: "esm", write: false });
const js = `window.MODELS=${JSON.stringify(models)};\n` + r.outputFiles[0].text;
const html = fs.readFileSync("src/page.html", "utf8").replace("/*JS*/", () => js.replace(/<\/script/g, "<\\/script"));
fs.mkdirSync("dist", { recursive: true });
fs.writeFileSync("dist/index.html", html);
console.log("dist/index.html", (html.length / 1e6).toFixed(2), "MB");

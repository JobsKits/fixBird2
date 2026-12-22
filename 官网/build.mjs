import { build } from "esbuild";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

const license = readFileSync(new URL("./node_modules/three/LICENSE", import.meta.url), "utf8");
await build({
  absWorkingDir: fileURLToPath(new URL(".", import.meta.url)),
  entryPoints: ["Src/scene.js"],
  bundle: true,
  format: "iife",
  minify: true,
  target: "es2022",
  banner: { js: "/*! Three.js\n" + license + "\n*/" },
  outfile: "scene.js",
});

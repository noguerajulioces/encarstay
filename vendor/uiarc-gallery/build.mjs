import assert from "node:assert/strict"
import { createHash } from "node:crypto"
import { mkdirSync, readdirSync, readFileSync, writeFileSync } from "node:fs"
import { resolve } from "node:path"
import { fileURLToPath } from "node:url"
import { gzipSync } from "node:zlib"
import { build } from "esbuild"

process.chdir(fileURLToPath(new URL(".", import.meta.url)))
const read = path => readFileSync(path, "utf8")
const registry = JSON.parse(read("../uiarc/registry.json"))
const items = registry.items.filter(item => item.type !== "registry:item")
const descriptions = JSON.parse(read("descriptions.json"))
assert.deepEqual(items.map(item => item.name).sort(), Object.keys(descriptions).sort())
assert.ok(Object.values(descriptions).every(description => description.trim()))

const { outputFiles, metafile } = await build({
  absWorkingDir: process.cwd(),
  entryPoints: ["preview.tsx"],
  bundle: true,
  outfile: "preview.js",
  write: false,
  metafile: true,
  format: "iife",
  platform: "browser",
  target: ["es2022", "safari17"],
  minify: true,
  jsx: "automatic",
  charset: "utf8",
  define: { "process.env.NODE_ENV": '"production"' },
  loader: { ".module.css": "local-css" },
  supported: { "inline-script": true, "inline-style": true },
  legalComments: "inline",
  tsconfigRaw: {},
  nodePaths: [resolve("node_modules")],
  alias: { "@/registry/lib/v2-avatars": resolve("pictures.ts"), "@": resolve("../uiarc") }
})

const files = new Set()
const packages = new Set()
for (const output of Object.values(metafile.outputs)) {
  for (const [path, input] of Object.entries(output.inputs)) {
    if (!input.bytesInOutput) continue
    files.add(path)
    const dependency = path.match(/^((?:.*\/)?node_modules\/(?:@[^/]+\/)?[^/]+)\//)
    if (dependency) packages.add(dependency[1])
  }
}

for (const item of items) {
  const source = item.files.find(file => file.path.endsWith(".tsx"))
  assert.ok(source && files.has(`../uiarc/${source.path}`), `Falta el código de ${item.name}`)
}

const licenses = [
  "UIArc\n\n" + read("../uiarc/LICENSE").trim(),
  "Inter\n\n" + read("../licenses/inter-OFL.txt").trim(),
  "Geist\n\n" + read("../licenses/geist-OFL.txt").trim()
]
const groups = new Map()
for (const root of [...packages].sort()) {
  const { name, version, license } = JSON.parse(read(`${root}/package.json`))
  const file = readdirSync(root).sort().find(file => /^licen[sc]e(?:\..+)?$/i.test(file))
  assert.ok(file, `Falta la licencia de ${name}`)
  const text = read(`${root}/${file}`).replaceAll("\r\n", "\n").trim()
  if (!groups.has(text)) groups.set(text, [])
  groups.get(text).push(`${name} ${version} (${license})`)
}
for (const [text, names] of groups) licenses.push(names.join("\n") + "\n\n" + text)

const fonts = ["Inter", "Geist"].map(name => {
  const path = `../../app/assets/stylesheets/fonts/${name.toLowerCase()}-latin-wght-normal.woff2`
  const data = readFileSync(path, "base64")
  return `@font-face{font-family:'${name} Variable';font-weight:100 900;font-display:swap;src:url(data:font/woff2;base64,${data}) format('woff2')}`
}).join("")
const script = outputFiles.find(file => file.path.endsWith(".js")).text
const css = outputFiles.find(file => file.path.endsWith(".css")).text
assert.doesNotMatch(script, /<\/script/i)
assert.doesNotMatch(css, /<\/style/i)
const hash = createHash("sha256").update(script).digest("base64")
const html = `<!doctype html>
<html lang="es" data-example="__EXAMPLE__" data-theme="__THEME__" data-category="__CATEGORY__">
<head>
<meta charset="utf-8">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'sha256-${hash}'; style-src 'unsafe-inline'; font-src data:; img-src data: blob:; connect-src 'none'; form-action 'none'; base-uri 'none'">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="referrer" content="no-referrer">
<title>UIArc · Encar Stays</title>
<style>${fonts}${css}</style>
</head>
<body><main id="root"></main><script>${script}</script></body>
</html>
`

mkdirSync("dist", { recursive: true })
writeFileSync("dist/preview.html.gz", gzipSync(html, { level: 9 }))
writeFileSync("dist/licenses.txt", licenses.join("\n\n-----\n\n") + "\n")
console.log(`UIArc · ${items.length} ejemplos verificados · ${packages.size} paquetes incluidos`)

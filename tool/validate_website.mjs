import fs from "node:fs";
import path from "node:path";
import process from "node:process";

const root = path.resolve("website");
const failures = [];
let placeholderCount = 0;

function walk(directory) {
  return fs.readdirSync(directory, { withFileTypes: true }).flatMap((entry) => {
    const target = path.join(directory, entry.name);
    return entry.isDirectory() ? walk(target) : [target];
  });
}

function fail(file, message) {
  failures.push(`${path.relative(root, file)}: ${message}`);
}

function attribute(tag, name) {
  const match = tag.match(new RegExp(`\\b${name}=(["'])(.*?)\\1`, "i"));
  return match?.[2];
}

function resolveLocalTarget(file, value) {
  const clean = value.split("#")[0].split("?")[0];
  if (!clean || clean.startsWith("mailto:") || clean.startsWith("tel:")) {
    return null;
  }
  if (/^[a-z][a-z0-9+.-]*:/i.test(clean) || clean.startsWith("//")) {
    return null;
  }
  const decoded = decodeURIComponent(clean);
  const target = decoded.startsWith("/CarePilot/")
    ? path.join(root, decoded.slice("/CarePilot/".length))
    : path.resolve(path.dirname(file), decoded);
  if (!target.startsWith(root)) {
    fail(file, `local reference escapes website root: ${value}`);
    return null;
  }
  return target;
}

function targetExists(target) {
  if (!target) return true;
  if (!fs.existsSync(target)) return false;
  return !fs.statSync(target).isDirectory() ||
    fs.existsSync(path.join(target, "index.html"));
}

if (!fs.existsSync(root)) {
  console.error("website directory is missing");
  process.exit(1);
}

const htmlFiles = walk(root).filter((file) => file.endsWith(".html"));
for (const file of htmlFiles) {
  const html = fs.readFileSync(file, "utf8");
  const name = path.relative(root, file);

  if (!/<html\b[^>]*\blang=(["'])[^"']+\1/i.test(html)) {
    fail(file, "missing document language");
  }
  if (!/<title>[^<]+<\/title>/i.test(html)) fail(file, "missing title");
  if (
    name !== "404.html" &&
    !/<meta\b[^>]*\bname=(["'])description\1[^>]*\bcontent=(["'])[^"']+\2/i.test(
      html,
    )
  ) {
    fail(file, "missing meta description");
  }
  if (name !== "404.html" && !/<link\b[^>]*\brel=(["'])canonical\1/i.test(html)) {
    fail(file, "missing canonical URL");
  }

  const ids = [...html.matchAll(/\bid=(["'])(.*?)\1/gi)].map(
    (match) => match[2],
  );
  const duplicates = ids.filter((id, index) => ids.indexOf(id) !== index);
  for (const id of new Set(duplicates)) fail(file, `duplicate id "${id}"`);

  for (const tag of html.match(/<(?:a|link|script|img)\b[^>]*>/gi) ?? []) {
    const reference = attribute(tag, tag.startsWith("<a") || tag.startsWith("<link") ? "href" : "src");
    if (!reference) continue;
    const target = resolveLocalTarget(file, reference);
    if (target && !targetExists(target)) {
      fail(file, `missing local target "${reference}"`);
    }
  }

  for (const tag of html.match(/<img\b[^>]*>/gi) ?? []) {
    if (attribute(tag, "alt") === undefined) fail(file, "image missing alt text");
    if (!attribute(tag, "width") || !attribute(tag, "height")) {
      fail(file, "image missing intrinsic width or height");
    }
  }

  placeholderCount += (html.match(/class=(["'])placeholder\1/g) ?? []).length;
}

const sitemap = fs.readFileSync(path.join(root, "sitemap.xml"), "utf8");
for (const file of htmlFiles) {
  const relative = path.relative(root, file);
  if (relative === "404.html") continue;
  const route =
    relative === "index.html"
      ? "https://flozi00.github.io/CarePilot/"
      : `https://flozi00.github.io/CarePilot/${relative.replace(/index\.html$/, "")}`;
  if (!sitemap.includes(`<loc>${route}</loc>`)) {
    fail(file, `route is missing from sitemap: ${route}`);
  }
}

if (failures.length) {
  console.error(`Website validation failed (${failures.length}):`);
  for (const failure of failures) console.error(`- ${failure}`);
  process.exit(1);
}

console.log(
  `Validated ${htmlFiles.length} HTML pages; ${placeholderCount} intentional release placeholders remain visible.`,
);

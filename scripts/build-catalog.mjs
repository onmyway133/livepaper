#!/usr/bin/env node
// Checks every folder in Wallpapers/ and writes catalog.json, the list the app reads from GitHub.
//
//   node scripts/build-catalog.mjs             check, then write catalog.json
//   node scripts/build-catalog.mjs --validate  check only; exits 1 on any problem
//
// No dependencies, so it runs on a stock Node 18+ in CI and on contributors' machines.

import { readdirSync, readFileSync, statSync, writeFileSync, existsSync } from 'node:fs';
import { join, relative, extname, sep } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(fileURLToPath(import.meta.url), '..', '..');
const wallpapersDir = join(root, 'Wallpapers');
const validateOnly = process.argv.includes('--validate');

// Licenses that let us host and redistribute the files. Anything else is rejected.
const LICENSES = new Set(['MIT', 'Apache-2.0', 'BSD-2-Clause', 'BSD-3-Clause', 'ISC', 'CC0-1.0', 'CC-BY-4.0', 'CC-BY-SA-4.0', 'Unlicense']);
// Lively wallpaper types the app can play: web, web with audio, video, GIF, picture.
const TYPES = new Set([1, 2, 7, 8, 11]);
const CATEGORIES = new Set(['Space', 'Nature', 'Abstract', 'Retro', 'Minimal', 'Video', 'Other']);
const BLOCKED_EXTENSIONS = new Set(['.exe', '.dll', '.app', '.dmg', '.pkg', '.sh', '.command', '.scpt', '.py', '.bat', '.ps1', '.jar', '.so', '.dylib']);
const MAX_FOLDER_BYTES = 25 * 1024 * 1024;
const MAX_FILE_BYTES = 20 * 1024 * 1024;
const MAX_THUMBNAIL_BYTES = 400 * 1024;
const ID_PATTERN = /^[a-z0-9]+(-[a-z0-9]+)*$/;
const IGNORED = new Set(['.DS_Store', 'Thumbs.db']);

function listFiles(dir) {
  const files = [];
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    if (IGNORED.has(entry.name)) continue;
    const path = join(dir, entry.name);
    if (entry.isSymbolicLink()) throw new Error(`symbolic links are not allowed: ${entry.name}`);
    if (entry.isDirectory()) files.push(...listFiles(path));
    else files.push(path);
  }
  return files;
}

// LivelyInfo.json keys are matched without case, like the app does, and a leading BOM is allowed.
function readJSON(path) {
  const text = readFileSync(path, 'utf8').replace(/^﻿/, '');
  return JSON.parse(text);
}

function lowerKeys(object) {
  return Object.fromEntries(Object.entries(object).map(([key, value]) => [key.toLowerCase(), value]));
}

function check(id) {
  const problems = [];
  const folder = join(wallpapersDir, id);
  if (!ID_PATTERN.test(id)) problems.push('folder name must be lowercase letters, digits, and dashes, like "ocean-dusk"');

  let files = [];
  try {
    files = listFiles(folder);
  } catch (error) {
    return { problems: [error.message] };
  }
  const relativeFiles = files.map(file => relative(folder, file).split(sep).join('/')).sort();

  let total = 0;
  for (const [index, file] of files.entries()) {
    const size = statSync(file).size;
    total += size;
    const name = relativeFiles[index];
    if (size > MAX_FILE_BYTES) problems.push(`${name} is ${(size / 1048576).toFixed(1)} MB; files must be under ${MAX_FILE_BYTES / 1048576} MB`);
    if (BLOCKED_EXTENSIONS.has(extname(name).toLowerCase())) problems.push(`${name}: programs and scripts other than web pages are not allowed`);
    if (/[^A-Za-z0-9._\-/]/.test(name)) problems.push(`${name}: use only letters, digits, dots, dashes, and underscores in file names`);
  }
  if (total > MAX_FOLDER_BYTES) problems.push(`the folder is ${(total / 1048576).toFixed(1)} MB; the limit is ${MAX_FOLDER_BYTES / 1048576} MB`);

  if (!relativeFiles.includes('LivelyInfo.json')) {
    problems.push('LivelyInfo.json is missing');
    return { problems };
  }

  let info;
  try {
    info = lowerKeys(readJSON(join(folder, 'LivelyInfo.json')));
  } catch (error) {
    problems.push(`LivelyInfo.json is not valid JSON: ${error.message}`);
    return { problems };
  }

  const title = String(info.title ?? '').trim();
  const description = String(info.desc ?? '').trim();
  const author = String(info.author ?? '').trim();
  const license = String(info.license ?? '').trim();
  const type = Number(info.type);
  const fileName = String(info.filename ?? '').trim();
  const thumbnail = String(info.thumbnail ?? '').trim();
  const category = String(info.category ?? '').trim();

  if (!title) problems.push('Title is empty');
  if (title.length > 40) problems.push('Title is longer than 40 characters');
  if (!description) problems.push('Desc is empty: describe what the wallpaper shows in one or two sentences');
  if (!author) problems.push('Author is empty');
  if (!LICENSES.has(license)) problems.push(`License "${license}" is not accepted. Use one of: ${[...LICENSES].join(', ')}`);
  if (!TYPES.has(type)) problems.push(`Type ${info.type} is not supported. Use 1 (web page), 2 (web page with audio), 7 (video), 8 (GIF), or 11 (picture)`);
  if (category && !CATEGORIES.has(category)) problems.push(`Category "${category}" is unknown. Use one of: ${[...CATEGORIES].join(', ')}`);
  if (!fileName || !relativeFiles.includes(fileName)) problems.push(`FileName "${fileName}" is not in the folder`);
  if (info.isabsolutepath === true) problems.push('IsAbsolutePath must be false');
  if (!thumbnail || !relativeFiles.includes(thumbnail)) {
    problems.push('add a thumbnail (thumbnail.jpg, 960×540) and name it in Thumbnail');
  } else if (statSync(join(folder, thumbnail)).size > MAX_THUMBNAIL_BYTES) {
    problems.push(`${thumbnail} is over ${MAX_THUMBNAIL_BYTES / 1024} KB; save it as a 960×540 JPEG`);
  }

  if (relativeFiles.includes('LivelyProperties.json')) {
    try {
      readJSON(join(folder, 'LivelyProperties.json'));
    } catch (error) {
      problems.push(`LivelyProperties.json is not valid JSON: ${error.message}`);
    }
  }

  // Wallpapers run offline and must not load code from other servers.
  for (const name of relativeFiles.filter(name => /\.(html?|js|css)$/i.test(name))) {
    const text = readFileSync(join(folder, name), 'utf8');
    if (/<script[^>]+src\s*=\s*["']?\s*(https?:)?\/\//i.test(text)) problems.push(`${name} loads a script from another server; copy the library into the folder instead`);
    if (/<link[^>]+href\s*=\s*["']?\s*(https?:)?\/\/[^"'>]+\.css/i.test(text)) problems.push(`${name} loads a style sheet from another server; copy it into the folder instead`);
    if (/@import\s+(url\()?["']?\s*(https?:)?\/\//i.test(text)) problems.push(`${name} imports from another server; copy it into the folder instead`);
  }

  const tags = Array.isArray(info.tags) ? info.tags.map(String) : [];
  return {
    problems,
    item: {
      id,
      title,
      description,
      author,
      license,
      source: info.source ? String(info.source) : (info.contact ? String(info.contact) : undefined),
      category: category || undefined,
      tags,
      type,
      fileName,
      arguments: info.arguments ? String(info.arguments) : undefined,
      thumbnail,
      version: Number.isInteger(info.version) ? info.version : 1,
      files: relativeFiles
    }
  };
}

const ids = existsSync(wallpapersDir)
  ? readdirSync(wallpapersDir, { withFileTypes: true }).filter(entry => entry.isDirectory()).map(entry => entry.name).sort()
  : [];

let failed = 0;
const items = [];
for (const id of ids) {
  const { problems, item } = check(id);
  if (problems.length) {
    failed++;
    console.error(`✗ ${id}`);
    for (const problem of problems) console.error(`    ${problem}`);
    if (process.env.GITHUB_ACTIONS) {
      for (const problem of problems) console.log(`::error file=Wallpapers/${id}/LivelyInfo.json::${id}: ${problem}`);
    }
  } else {
    console.log(`✓ ${id}`);
    items.push(item);
  }
}

if (failed) {
  console.error(`\n${failed} of ${ids.length} wallpapers need changes. See CONTRIBUTING.md.`);
  process.exit(1);
}

if (!validateOnly) {
  items.sort((a, b) => a.title.localeCompare(b.title));
  const catalog = { version: 1, wallpapers: items };
  writeFileSync(join(root, 'catalog.json'), JSON.stringify(catalog, null, 2) + '\n');
  console.log(`\nWrote catalog.json with ${items.length} wallpapers.`);
} else {
  console.log(`\nAll ${ids.length} wallpapers pass.`);
}

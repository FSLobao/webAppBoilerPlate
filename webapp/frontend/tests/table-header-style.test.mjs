/**
 * Keep table heading labels visually consistent without making non-sortable headers interactive.
 */

import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import test from "node:test";

const HTML_URL = new URL("../index.html", import.meta.url);
const STYLESHEET_URL = new URL("../styles.css", import.meta.url);

async function readHeaders() {
  const html = await readFile(HTML_URL, "utf8");
  const header = html.match(/<thead\b[^>]*>([\s\S]*?)<\/thead>/)?.[1];

  assert.ok(header, "Expected the users table header in index.html.");

  return [...header.matchAll(/<th\b[^>]*>([\s\S]*?)<\/th>/g)].map((match) => match[1]);
}

test("all column headings share the GOV.BR button appearance class", async () => {
  const headers = await readHeaders();

  assert.equal(headers.length, 5);
  for (const header of headers) {
    assert.match(header, /class="[^"]*\bbr-button\b[^"]*\btable-column-heading\b/);
  }
});

test("only sortable column headings remain actual buttons", async () => {
  const headers = await readHeaders();
  const sortableButtons = headers.flatMap((header) => [
    ...header.matchAll(/<button\b[^>]*data-sort-field="([^"]+)"/g)
  ]);
  const staticLabels = headers.flatMap((header) => [
    ...header.matchAll(/<span\b([^>]*)>(Foto|Ações)<\/span>/g)
  ]);

  assert.deepEqual(
    sortableButtons.map((match) => match[1]),
    ["name", "email", "location"]
  );
  assert.deepEqual(
    staticLabels.map((match) => match[2]),
    ["Foto", "Ações"]
  );
  for (const [attributes] of staticLabels) {
    assert.match(attributes, /\btable-column-heading-static\b/);
    assert.doesNotMatch(attributes, /\btabindex\s*=/);
  }
});

test("static heading labels use a default cursor and no button hover or active fill", async () => {
  const stylesheet = await readFile(STYLESHEET_URL, "utf8");

  assert.match(
    stylesheet,
    /\.table-column-heading-static\s*\{[^}]*cursor:\s*default\s*;/s
  );
  assert.match(
    stylesheet,
    /\.br-table th > \.table-column-heading-static:not\(:disabled\):not\(:disabled\):hover,\s*\.br-table th > \.table-column-heading-static:not\(:disabled\):not\(:disabled\):active\s*\{[^}]*background-image:\s*none\s*;/s
  );
});

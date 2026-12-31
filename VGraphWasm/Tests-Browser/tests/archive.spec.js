// A diagram and its images in one file, `.vglz` (ADR-0051). What only a browser shows:
// the bytes of a file on their way in and out, and that every image is in hand at a save.

import { test, expect } from '@playwright/test';
import { s, sel, openEditor, openEditorAt, openVGLFile, savedNameOf, vglText, serveSrc, pickView } from '../helpers/editor.js';
import { png, zip } from '../helpers/files.js';

const vgl = `vgraph demo: IBIS, images "Demo" {
  // é 日本
  node q: Question "Q";
  node a: Image "A" [image: "photos/a.png"];
  node b: Image "B" [image: "https://pictures.example/b.png"];
  edge q -> a;
  edge q -> b;
}
vview words "Words" { exclude node a, b; }
`;
const images = `${s.svg} .vgraph-node image`;
const withImages = 'Save VGL with images';

const openArchive = (page, name, buffer) =>
  page.locator(s.fileInput).setInputFiles({ name, mimeType: 'application/octet-stream', buffer });

async function save(page) {
  await page.locator(s.fileMenuButton).click();
  const [download] = await Promise.all([
    page.waitForEvent('download'), page.locator(s.fileMenuItem, { hasText: withImages }).click(),
  ]);
  const chunks = [];
  for await (const chunk of await download.createReadStream()) chunks.push(chunk);
  return { name: download.suggestedFilename(), bytes: Buffer.concat(chunks) };
}

async function fillBoth(page) {
  const chooser = page.waitForEvent('filechooser');
  await page.locator(`${sel.node('a')} .vgraph-missing-image`).click();
  await (await chooser).setFiles({ name: 'a.png', mimeType: 'image/png', buffer: png(120, 60, true) });
  await expect(page.locator(images)).toHaveCount(1);
  await page.locator(`${sel.node('b')} .vgraph-missing-image`).click();
  await expect(page.locator(images)).toHaveCount(2);
}

test('a diagram saved with its images shows them elsewhere, without a click or the website, and after a reload', async ({ page, browser }) => {
  await serveSrc(page, 'https://pictures.example/**', png(80, 40), { contentType: 'image/png' });
  await openEditorAt(page, '');
  await openVGLFile(page, 'trip.vgl', vgl);
  await fillBoth(page);
  // Only what the shown view draws is remembered at first.
  await pickView(page, 'Words');
  await page.reload();
  await expect(page.locator(sel.node('q'))).toBeVisible();
  await expect(page.locator(images)).toHaveCount(0);
  await page.waitForTimeout(300);
  const saved = await save(page);
  expect(saved.name).toBe('trip.vglz');
  await expect(page.locator(s.status)).toHaveText(/^\s*Saved trip\.vglz( — View: Words)?$/);

  const elsewhere = await browser.newContext({ baseURL: new URL(page.url()).origin });
  const other = await elsewhere.newPage();
  let asked = 0;
  await other.route('https://pictures.example/**', (route) => { asked += 1; return route.abort(); });
  await openEditorAt(other, '');
  await openArchive(other, saved.name, saved.bytes);
  await expect(other.locator(images)).toHaveCount(2);
  expect(await vglText(other)).toBe(vgl);
  const shown = await other.locator(images).evaluateAll((all) => all.map((image) => image.getAttribute('href').split(',')[1]));
  expect(shown.sort()).toEqual([png(120, 60, true), png(80, 40)].map((image) => image.toString('base64')).sort());
  await other.reload();
  await expect(other.locator(images)).toHaveCount(2);
  expect(asked).toBe(0);
  expect((await save(other)).bytes.equals(saved.bytes)).toBe(true);
  await elsewhere.close();
});

test('an image the editor does not have is named, and the rest is saved', async ({ page }) => {
  await openEditor(page, vgl);
  await save(page);
  await expect(page.locator(s.status)).toContainText('without https://pictures.example/b.png, photos/a.png');
});

test('a diagram without images is offered as a plain VGL only', async ({ page }) => {
  await openEditor(page, 'vgraph demo: IBIS { node q: Question "Q"; }');
  await page.locator(s.fileMenuButton).click();
  await expect(page.locator(s.fileMenuItem, { hasText: /^Save VGL/ })).toHaveCount(1);
});

test('a folder that something else compressed opens, several megabytes large, also through ?src=', async ({ page }) => {
  const large = png(1600, 1400, true);
  expect(large.length).toBeGreaterThan(6_000_000);
  const packed = zip({ 'trip/trip.vgl': vgl, 'trip/photos/a.png': large, '__MACOSX/trip/._trip.vgl': 'x' });
  await openEditorAt(page, '');
  await openArchive(page, 'trip.vglz', packed);
  await expect(page.locator(images)).toHaveCount(1);
  expect(await savedNameOf(page, 'Save SVG')).toBe('trip.vithanco.svg');

  await serveSrc(page, 'https://files.example/**', zip({ 'm.vgl': vgl, 'photos/a.png': png(20, 10) }));
  await openEditorAt(page, '?src=https://files.example/some/map.vglz');
  await expect(page.locator(images)).toHaveCount(1);
  expect(await savedNameOf(page, 'Save VGL')).toBe('map.vgl');
});

// Whole numbers have 32 bits here and 64 in the native tests.
test('a damaged archive says so and leaves the open diagram as it is', async ({ page }) => {
  const errors = [];
  page.on('pageerror', (error) => errors.push(error.message));
  await openEditor(page, 'vgraph demo: IBIS { node q: Question "Stays"; }');
  const whole = zip({ 'm.vgl': vgl });
  const entry = whole.lastIndexOf(Buffer.from([0x50, 0x4b, 1, 2]));
  const end = whole.length - 22;
  // Where the directory gives the checksum, both sizes, the length of the name and the
  // start, and where the end of the file gives the number of entries and their start.
  const fields = [[entry + 16, 4], [entry + 20, 4], [entry + 24, 4], [entry + 28, 2], [entry + 42, 4], [end + 10, 2], [end + 16, 4]];
  for (const [at, count] of fields) {
    for (const value of [0xff, 0x7f]) {
      const broken = Buffer.from(whole);
      broken.fill(0xff, at, at + count - 1);
      broken[at + count - 1] = value;
      await openArchive(page, `broken-${at}-${value}.vglz`, broken);
      await expect(page.locator(s.status)).toContainText(`broken-${at}-${value}.vglz cannot be opened`);
    }
  }
  await openArchive(page, 'photos.vglz', zip({ 'a.png': png(2, 2) }));
  await expect(page.locator(s.status)).toContainText('holds no .vgl file');
  await expect(page.locator(s.svg)).toContainText('Stays');
  expect(errors).toEqual([]);
});

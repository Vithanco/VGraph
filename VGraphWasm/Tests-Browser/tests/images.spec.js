// Images in a diagram (ADR-0051). What only a browser shows: that a picked file is
// drawn and remembered, that a website is asked only on a click, and the corner drag.

import { test, expect } from '@playwright/test';
import { deflateSync, crc32 } from 'node:zlib';
import { s, sel, openEditor, vglText, rectOf, centreOf, zoomControl, openEditorAt, openVGLFile, savedNameOf, savedSVG, serveSrc } from '../helpers/editor.js';

// Noise, so that `bytes` is about how large the file gets.
function png(width, height, noisy = false) {
  const chunk = (type, data) => {
    const body = Buffer.concat([Buffer.from(type), data]);
    const length = Buffer.alloc(4);
    length.writeUInt32BE(data.length);
    const crc = Buffer.alloc(4);
    crc.writeUInt32BE(crc32(body));
    return Buffer.concat([length, body, crc]);
  };
  const header = Buffer.from([0, 0, 0, 0, 0, 0, 0, 0, 8, 2, 0, 0, 0]);
  header.writeUInt32BE(width, 0);
  header.writeUInt32BE(height, 4);
  let seed = 1;
  const rows = Buffer.alloc(height * (width * 3 + 1));
  if (noisy) for (let i = 0; i < rows.length; i++) rows[i] = i % (width * 3 + 1) ? (seed = (seed * 48271) % 2147483647) & 255 : 0;
  return Buffer.concat([
    Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
    chunk('IHDR', header), chunk('IDAT', deflateSync(rows)), chunk('IEND', Buffer.alloc(0)),
  ]);
}

const meeting = (image) => `vgraph demo: IBIS, images "Demo" {
  node kc: Answer "KC";
  node photo: Image "KCBY"${image};
  edge kc -> photo;
}`;

const box = `${sel.node('photo')} .vgraph-missing-image`;
const image = `${sel.node('photo')} image`;
const corner = `${sel.node('photo')} .vgraph-image-corner`;

async function pick(page, open, name, buffer = png(120, 60)) {
  const chooser = page.waitForEvent('filechooser');
  await open();
  await (await chooser).setFiles({ name, mimeType: 'image/png', buffer });
}

const hrefBytes = (page) =>
  page.locator(image).evaluate((shown) => atob(shown.getAttribute('href').split(',')[1]).length);

test('clicking the box of an image asks for the file, draws it and writes its name and size', async ({ page }) => {
  await openEditor(page, meeting(''));
  await expect(page.locator(image)).toHaveCount(0);

  await pick(page, () => page.locator(box).click(), 'KC 1.png');

  await expect(page.locator(image)).toHaveAttribute('width', '120');
  expect(await hrefBytes(page)).toBe(png(120, 60).length);
  expect(await vglText(page)).toContain('image: "KC 1.png"');
  expect(await vglText(page)).toContain('imageSize: "120,60"');

  await page.locator(s.undo).click();
  await expect(page.locator(box)).toBeVisible();
  expect(await vglText(page)).not.toContain('KC 1.png');
});

test('a file for an address that ends in its name leaves the document as it is', async ({ page }) => {
  await openEditor(page, meeting(' [image: "photos/a.png", imageSize: "60,30"]'));
  const before = await vglText(page);
  await pick(page, () => page.locator(box).click(), 'a.png');
  await expect(page.locator(image)).toHaveAttribute('width', '60');
  expect(await vglText(page)).toBe(before);
});

test('this browser shows the image again after a reload', async ({ page }) => {
  await openEditor(page, meeting(' [image: "a.png"]'));
  await pick(page, () => page.locator(box).click(), 'a.png');
  await expect(page.locator(image)).toHaveAttribute('width', '120');
  await page.reload();
  await expect(page.locator(image)).toHaveAttribute('width', '120');
});

test('the menu chooses another image, and a file that is none says so', async ({ page }) => {
  await openEditor(page, meeting(' [image: "a.png"]'));
  await pick(page, () => page.locator(box).click(), 'a.png');
  await expect(page.locator(image)).toHaveAttribute('width', '120');

  const choose = async () => {
    await page.locator(image).click({ button: 'right' });
    await page.locator(s.menuItem, { hasText: 'Choose image…' }).click();
  };
  await pick(page, choose, 'b.png', png(40, 40));
  await expect(page.locator(image)).toHaveAttribute('width', '40');
  expect(await vglText(page)).toMatch(/image: "?b\.png/);

  await pick(page, choose, 'c.png', Buffer.from('not an image'));
  await expect(page.locator(s.status)).toContainText('not a JPEG, PNG, GIF, WebP or SVG');
  expect(await vglText(page)).toMatch(/image: "?b\.png/);
});

for (const zoom of ['fit', 'zoomed out']) {
  test(`dragging the corner resizes the image under the pointer and keeps its proportions (${zoom})`, async ({ page }) => {
    await openEditor(page, meeting(' [image: "a.png", imageSize: "200,100"]'));
    if (zoom === 'zoomed out') for (let i = 0; i < 3; i++) await zoomControl(page, '−');
    const before = await rectOf(page, `${box} rect`);
    await page.locator(sel.node('photo')).hover();
    const start = await centreOf(page, corner);
    await page.mouse.move(start.x, start.y);
    await page.mouse.down();
    await page.mouse.move(start.x + before.width / 4, start.y, { steps: 3 });
    await page.mouse.move(start.x + before.width / 2, start.y, { steps: 3 });
    await expect(page.locator(s.cargo)).toHaveCount(1);
    await page.mouse.up();

    await expect(page.locator(s.cargo)).toHaveCount(0);
    const [, width, height] = (await vglText(page)).match(/imageSize: "(\d+),(\d+)"/);
    expect(Math.abs(width - 300)).toBeLessThan(4);
    expect(width / height).toBeCloseTo(2, 1);
  });
}

test('a size can be typed', async ({ page }) => {
  await openEditor(page, meeting(' [image: "a.png", imageSize: "200,100"]'));
  await page.locator(box).click({ button: 'right' });
  await page.locator(s.menuItem, { hasText: 'Image size…' }).click();
  await expect(page.locator(s.ctxInput)).toHaveValue('200 × 100');
  await page.locator(s.ctxInput).fill('100');
  await page.keyboard.press('Enter');
  expect(await vglText(page)).toContain('imageSize: "100,50"');
});

test('a web address is loaded only when its box is clicked, and is remembered', async ({ page }) => {
  let asked = 0;
  await page.route('https://pictures.example/**', (route) => {
    asked += 1;
    return route.fulfill({ body: png(80, 40), contentType: 'image/png', headers: { 'access-control-allow-origin': '*' } });
  });
  await openEditor(page, meeting(' [image: "https://pictures.example/a.png"]'));
  await page.waitForTimeout(300);
  expect(asked).toBe(0);
  await page.locator(box).click();
  await expect(page.locator(image)).toHaveAttribute('width', '80');
  await page.reload();
  await expect(page.locator(image)).toHaveAttribute('width', '80');
  expect(asked).toBe(1);
});

// The page's own request is stopped; an `<img>` is still let through, as a website without CORS does.
const refusing = (route) =>
  route.request().resourceType() === 'fetch' ? route.abort() : route.fulfill({ body: png(80, 40), contentType: 'image/png' });

const failures = {
  'is gone': [(route) => route.fulfill({ status: 404, body: 'Not found' }), 'no image was found at https://pictures.example/a.png'],
  'does not answer': [(route) => route.abort(), 'no image was found at https://pictures.example/a.png'],
  'is a page now': [(route) => route.fulfill({ body: '<html></html>', contentType: 'text/html' }), 'no image was found at https://pictures.example/a.png'],
  'may not be copied': [refusing, 'may not be copied by other websites'],
};

for (const [what, [answer, warning]] of Object.entries(failures)) {
  test(`a web address that ${what} is a warning that stays, until there is an image`, async ({ page }) => {
    await page.route('https://pictures.example/**', answer);
    await openEditor(page, meeting(' [image: "https://pictures.example/a.png"]'));
    await expect(page.locator(s.diagnostics)).not.toContainText('pictures.example');

    await page.locator(box).click();
    await expect(page.locator(s.diagnostics)).toContainText(warning);
    await expect(page.locator(s.status)).toContainText(warning);

    await page.locator(sel.node('kc')).click({ button: 'right' });
    await page.locator(s.menuItem, { hasText: 'Delete' }).click();
    await expect(page.locator(sel.node('kc'))).toHaveCount(0);
    await expect(page.locator(s.diagnostics)).toContainText(warning);

    await pick(page, () => page.locator(box).click(), 'a.png');
    await expect(page.locator(image)).toHaveCount(1);
    await expect(page.locator(s.diagnostics)).not.toContainText('pictures.example');
    expect(await vglText(page)).toContain('https://pictures.example/a.png');
  });
}

test('without a connection nothing is said about the address, and the next click tries again', async ({ page, context }) => {
  // A route also answers offline, so it has to fail by itself.
  let connected = false;
  await page.route('https://pictures.example/**', (route) =>
    connected ? route.fulfill({ body: png(80, 40), contentType: 'image/png' }) : route.abort('internetdisconnected'));
  await openEditor(page, meeting(' [image: "https://pictures.example/a.png"]'));
  await context.setOffline(true);
  await page.locator(box).click();
  await expect(page.locator(s.status)).toContainText('No connection');
  await expect(page.locator(s.diagnostics)).not.toContainText('pictures.example');
  await context.setOffline(false);
  connected = true;
  await page.locator(box).click();
  await expect(page.locator(image)).toHaveAttribute('width', '80');
});

test('a saved SVG contains the image, also one of several megabytes, and opens again', async ({ page }) => {
  const large = png(1100, 1000, true);
  expect(large.length).toBeGreaterThan(3_000_000);
  await openEditor(page, meeting(' [image: "a.png", imageSize: "200,180"]'));
  await pick(page, () => page.locator(box).click(), 'a.png', large);
  await expect(page.locator(image)).toHaveCount(1);

  const saved = await savedSVG(page);
  expect(saved).toContain(`data:image/png;base64,${large.toString('base64')}`);

  await openVGLFile(page, 'demo.vithanco.svg', saved);
  await expect.poll(() => vglText(page)).toContain('imageSize: "200,180"');
});

test('a saved SVG shows its web image where the website is gone, also after a reload, and lends it to no other document', async ({ page, browser }) => {
  await serveSrc(page, 'https://pictures.example/**', png(80, 40), { contentType: 'image/png' });
  await openEditor(page, meeting(' [image: "https://pictures.example/a.png"]'));
  await page.locator(box).click();
  await expect(page.locator(image)).toHaveCount(1);
  const saved = await savedSVG(page);

  const elsewhere = await browser.newContext({ baseURL: new URL(page.url()).origin });
  const other = await elsewhere.newPage();
  let asked = 0;
  await other.route('https://pictures.example/**', (route) => { asked += 1; return route.abort(); });
  await openEditorAt(other, '');
  await openVGLFile(other, 'trip.vithanco.svg', saved);
  await expect(other.locator(image)).toHaveAttribute('width', '80');
  expect(await hrefBytes(other)).toBe(png(80, 40).length);
  expect(await vglText(other)).toContain('https://pictures.example/a.png');

  await other.reload();
  await expect(other.locator(image)).toHaveAttribute('width', '80');

  await openVGLFile(other, 'unrelated.vgl', meeting(' [image: "https://pictures.example/a.png"]'));
  await expect(other.locator(box)).toBeVisible();
  await expect(other.locator(image)).toHaveCount(0);
  expect(asked).toBe(0);
  await elsewhere.close();
});

test('an image can still be exchanged after its document brought one', async ({ page }) => {
  await openEditor(page, meeting(' [image: "https://pictures.example/a.png"]'));
  await page.route('https://pictures.example/**', (route) => route.abort());
  await page.locator(box).click();
  await expect(page.locator(s.diagnostics)).toContainText('no image was found');
  await pick(page, () => page.locator(box).click(), 'a.png', png(80, 40));
  expect(await hrefBytes(page)).toBe(png(80, 40).length);
  await page.locator(image).click({ button: 'right' });
  await pick(page, () => page.locator(s.menuItem, { hasText: 'Choose image…' }).click(), 'a.png', png(90, 45, true));
  await expect.poll(() => hrefBytes(page)).toBe(png(90, 45, true).length);
});

// Whole numbers have 32 bits here and 64 in the native tests.
test('a damaged photo is refused or shown, and the editor goes on', async ({ page }) => {
  const errors = [];
  page.on('pageerror', (error) => errors.push(error.message));
  const photo = Buffer.concat([
    Buffer.from([0xff, 0xd8, 0xff, 0xe1, 0x00, 0x20]), Buffer.from('Exif\0\0MM\0*'), Buffer.from([0x7f, 0xff, 0xff, 0xff]),
    Buffer.alloc(16), Buffer.from([0xff, 0xc0, 0, 17, 8, 0, 20, 0, 30, 3, 1, 0x22, 0, 2, 0x11, 1, 3, 0x11, 1]),
  ]);
  await openEditor(page, meeting(''));
  await pick(page, () => page.locator(box).click(), 'a.jpg', photo);
  await expect(page.locator(image)).toHaveAttribute('width', '30');
  expect(errors).toEqual([]);
});

for (const attributes of ['imageSize: "10000000000,10000000000"', 'position: "10000000000,10000000000"']) {
  test(`an absurdly large ${attributes.split(':')[0]} does not stop the editor`, async ({ page }) => {
    await openEditor(page, meeting(` [image: "a.png", ${attributes}]`).replace('{', '{\n  layout: manual;'));
    await expect(page.locator(sel.node('kc'))).toHaveCount(1);
  });
}

test('an address that failed is no warning in a document that brought its image', async ({ page }) => {
  const address = ' [image: "https://pictures.example/a.png"]';
  await serveSrc(page, 'https://pictures.example/**', png(80, 40), { contentType: 'image/png' });
  await openEditor(page, meeting(address));
  await page.locator(box).click();
  await expect(page.locator(image)).toHaveCount(1);
  const saved = await savedSVG(page);

  await page.evaluate(() => indexedDB.deleteDatabase('vgraph.editor.images'));
  await page.unroute('https://pictures.example/**');
  await page.route('https://pictures.example/**', (route) => route.abort());
  await openEditor(page, meeting(address));
  await page.locator(box).click();
  await expect(page.locator(s.diagnostics)).toContainText('no image was found');
  await openVGLFile(page, 'trip.vithanco.svg', saved);
  await expect(page.locator(image)).toHaveCount(1);
  await expect(page.locator(s.diagnostics)).not.toContainText('no image was found');
});

test('an example chosen after a file has its own name and images', async ({ page }) => {
  await openEditor(page, meeting(''));
  const example = 'Images extension — A Meeting with its Whiteboard';
  const whiteboard = 'vgraph demo: IBIS, images { node photo: Image "Plan" [image: "whiteboard.jpg"]; node q: Question "Q"; edge q -> photo; }';
  await openVGLFile(page, 'trip.vgl', whiteboard);
  await pick(page, () => page.locator(box).click(), 'whiteboard.jpg');
  await expect(page.locator(image)).toHaveCount(1);
  await page.locator('select').first().selectOption(example);
  await expect(page.locator(box)).toBeVisible();
  expect(await savedNameOf(page, 'Save VGL')).toBe('vgraph-diagram.vgl');
});

test('several remembered images are drawn together', async ({ page }) => {
  const names = ['a', 'b', 'c', 'd'];
  const vgl = `vgraph demo: IBIS, images { node q: Question "Q"; ${names.map((name) => `node ${name}: Image "${name}" [image: "${name}.png"]; edge q -> ${name};`).join(' ')} }`;
  await openEditor(page, vgl);
  for (const name of names) await pick(page, () => page.locator(`${sel.node(name)} .vgraph-missing-image`).click(), `${name}.png`);
  await expect(page.locator(`${s.svg} image`)).toHaveCount(names.length);
  await page.addInitScript(() => {
    window.__counts = new Set();
    const look = () => { window.__counts.add(document.querySelectorAll('.vgraph-node image').length); requestAnimationFrame(look); };
    look();
  });
  await page.reload();
  await expect(page.locator(`${s.svg} image`)).toHaveCount(names.length);
  expect(await page.evaluate(() => [...window.__counts])).toEqual([0, names.length]);
});

test('text a page sends to the editor belongs to the open document', async ({ page }) => {
  // The page keeps the editor's functions to itself.
  await page.route('**/index.html?*', async (route) => {
    const answer = await route.fetch();
    const body = (await answer.text()).replace("exports.mountEditor('editor-root')", "window.vgraphEditor = exports; $&");
    await route.fulfill({ response: answer, body });
  });
  await openEditor(page, meeting(''));
  const vgl = (label) => `vgraph demo: IBIS, images { node photo: Image "${label}" [image: "a.png"]; node q: Question "Q"; edge q -> photo; }`;
  await openVGLFile(page, 'trip.vgl', vgl('Before'));
  await pick(page, () => page.locator(box).click(), 'a.png');
  await expect(page.locator(image)).toHaveCount(1);
  await page.evaluate((text) => window.vgraphEditor.setEditorVGL(text), vgl('After'));
  await expect(page.locator(s.svg)).toContainText('After');
  await expect(page.locator(image)).toHaveCount(1);
  expect(await savedNameOf(page, 'Save VGL')).toBe('trip.vgl');
});

test('two different files with the same name are two images, also after a reload', async ({ page }) => {
  // Not in the address: a reload would open that again, without the names given to the images.
  await openEditorAt(page, '');
  await openVGLFile(page, 'two.vgl', 'vgraph demo: IBIS, images { node q: Question "Q"; node a: Image "A"; node b: Image "B"; edge q -> a; edge q -> b; }');
  const widths = () => page.locator(`${s.svg} image`).evaluateAll((shown) => shown.map((image) => image.getAttribute('width')));
  await pick(page, () => page.locator(`${sel.node('a')} .vgraph-missing-image`).click(), 'image.jpg', png(80, 40));
  await expect.poll(widths).toEqual(['80']);
  await pick(page, () => page.locator(`${sel.node('b')} .vgraph-missing-image`).click(), 'image.jpg', png(30, 90));
  await expect.poll(widths).toEqual(['80', '30']);
  await expect(page.locator(s.status)).toContainText('image 2.jpg');
  const bytes = () => page.locator(`${s.svg} image`).evaluateAll((shown) => shown.map((image) => image.getAttribute('href')));
  const before = await bytes();
  expect(new Set(before).size).toBe(2);
  await page.reload();
  await expect.poll(bytes).toEqual(before);
});

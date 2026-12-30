// Laying a diagram out by hand (ADR-0049). What only a browser shows: that a
// node ends up under the pointer whatever the zoom, and that nothing else moves
// on screen.

import { test, expect } from '@playwright/test';
import { s, sel, openEditor, vglText, rectOf, zoomControl } from '../helpers/editor.js';

const auto = `vgraph demo: ConceptMap "Demo" {
  node idea: Concept "Idea";
  node leadsTo: Relation "leads to";
  node detail: Concept "Detail";
  edge idea -> leadsTo;
  edge leadsTo -> detail;
}`;

const manual = `vgraph demo: ConceptMap "Demo" {
  layout: manual;
  node idea: Concept "Idea" [position: "0,0"];
  node leadsTo: Relation "leads to" [position: "0,110"];
  node detail: Concept "Detail" [position: "0,220"];
  group box "Box" {
    node one: Concept "One" [position: "250,60"];
    node two: Concept "Two" [position: "250,160"];
  }
  edge idea -> leadsTo;
  edge leadsTo -> detail;
}`;

const pick = async (page, name) => {
  await page.locator(s.layoutMenuButton).click();
  await page.locator(s.layoutMenuItem, { hasText: name }).click();
};

const centre = (r) => ({ x: r.left + r.width / 2, y: r.top + r.height / 2 });

// A redraw glides, so a position only counts once it stops changing.
async function settled(page, selector) {
  let last = await rectOf(page, selector);
  for (;;) {
    await page.waitForTimeout(120);
    const now = await rectOf(page, selector);
    if (Math.abs(now.left - last.left) < 0.05 && Math.abs(now.top - last.top) < 0.05) return now;
    last = now;
  }
}

async function dragBy(page, from, dx, dy, { drop = true } = {}) {
  await page.mouse.move(from.x, from.y);
  await page.mouse.down();
  await page.mouse.move(from.x + dx / 2, from.y + dy / 2);
  await page.mouse.move(from.x + dx, from.y + dy, { steps: 3 });
  if (drop) await page.mouse.up();
}

test('switching to manual stores the positions and leaves the picture as it was', async ({ page }) => {
  await openEditor(page, auto);
  await expect(page.locator(s.layoutMenuButton)).toContainText('Auto layout');
  const before = await settled(page, sel.node('detail'));

  await pick(page, 'Manual layout');

  await expect(page.locator(s.layoutMenuButton)).toContainText('Manual layout');
  const vgl = await vglText(page);
  expect(vgl).toContain('layout: manual');
  expect(vgl.match(/position:/g)).toHaveLength(3);
  const after = await settled(page, sel.node('detail'));
  expect(Math.abs(after.left - before.left)).toBeLessThan(2);
  expect(Math.abs(after.top - before.top)).toBeLessThan(2);
});

test('switching back warns, and undo restores the positions', async ({ page }) => {
  await openEditor(page, manual);
  const before = await vglText(page);

  await pick(page, 'Auto layout');
  await expect(page.locator(s.menuHead)).toContainText("deletes every node's position");
  await page.locator(s.menuItem, { hasText: 'Cancel' }).click();
  expect(await vglText(page)).toBe(before);

  await pick(page, 'Auto layout');
  await page.locator(s.menuItem, { hasText: 'Switch to auto layout' }).click();
  expect(await vglText(page)).not.toContain('position');

  await page.locator(s.undo).click();
  expect((await vglText(page)).match(/position:/g)).toHaveLength(5);
  await expect(page.locator(s.layoutMenuButton)).toContainText('Manual layout');
});

for (const zoom of ['fit', '100%', 'zoomed out']) {
  test(`a dragged node ends up where it was dropped, and nothing else moves (${zoom})`, async ({ page }) => {
    await openEditor(page, manual);
    if (zoom !== 'fit') await zoomControl(page, '100%');
    if (zoom === 'zoomed out') {
      await page.locator(s.displayButton).click();
      await page.locator(`${sel.displayPanel} button`, { hasText: '−' }).click();
      await page.locator(`${sel.displayPanel} button`, { hasText: '−' }).click();
      await page.mouse.click(5, 5);
    }
    const [idea, detail] = [await settled(page, sel.node('idea')), await settled(page, sel.node('detail'))];

    // Within the picture, so that the frame stays the same.
    await dragBy(page, centre(detail), 90, -20, { drop: false });
    await expect(page.locator(s.cargo)).toHaveCount(1);
    await page.mouse.up();
    await expect(page.locator(s.cargo)).toHaveCount(0);

    const [ideaAfter, detailAfter] = [await settled(page, sel.node('idea')), await settled(page, sel.node('detail'))];
    expect(Math.abs(detailAfter.left - detail.left - 90)).toBeLessThan(2.5);
    expect(Math.abs(detailAfter.top - detail.top + 20)).toBeLessThan(2.5);
    expect(Math.abs(ideaAfter.left - idea.left)).toBeLessThan(1);
    expect(Math.abs(ideaAfter.top - idea.top)).toBeLessThan(1);
  });
}

test('a node moved by less than its own size still moves', async ({ page }) => {
  await openEditor(page, manual);
  await dragBy(page, centre(await settled(page, sel.node('detail'))), 8, 6);
  expect(await vglText(page)).not.toContain('position: "0,220"');
});

test('a node dropped inside a frame joins the group, and a group takes its nodes along', async ({ page }) => {
  await openEditor(page, manual);
  await zoomControl(page, '100%');
  const [detail, one, two] = [
    centre(await settled(page, sel.node('detail'))), centre(await settled(page, sel.node('one'))),
    centre(await settled(page, sel.node('two'))),
  ];
  await dragBy(page, detail, one.x - detail.x, (one.y + two.y) / 2 - detail.y);
  expect(await vglText(page)).toMatch(/group box[\s\S]*node detail/);

  const label = centre(await settled(page, s.groupLabel));
  await dragBy(page, label, 10, 40);
  const vgl = await vglText(page);
  expect(vgl).toContain('position: "260,100"');
  expect(vgl).toContain('position: "260,200"');
  expect(vgl).toContain('position: "0,110"');
});

test('a node dropped on another connects, and stays where it is', async ({ page }) => {
  await openEditor(page, manual);
  const [one, relation] = [centre(await settled(page, sel.node('one'))), centre(await settled(page, sel.node('leadsTo')))];
  await dragBy(page, one, relation.x - one.x, relation.y - one.y);
  const vgl = await vglText(page);
  expect(vgl).toMatch(/edge one -> leadsTo/);
  expect(vgl).toContain('position: "250,60"');
});

test('several selected nodes move together', async ({ page }) => {
  await openEditor(page, manual);
  await zoomControl(page, '100%');
  await page.locator(sel.node('one')).click();
  await page.locator(sel.node('detail')).click({ modifiers: ['Shift'] });
  await dragBy(page, centre(await settled(page, sel.node('detail'))), 40, -10);
  const vgl = await vglText(page);
  expect(vgl).toContain('position: "40,210"');
  expect(vgl).toContain('position: "290,50"');
});

test('a node dropped left of everything does not push the rest away when there is room to scroll', async ({ page }) => {
  await page.setViewportSize({ width: 760, height: 500 });
  await openEditor(page, manual);
  await zoomControl(page, '100%');
  await page.locator(s.preview).evaluate((pane) => { pane.scrollLeft = 0; });
  const [two, detail] = [await settled(page, sel.node('two')), await settled(page, sel.node('detail'))];
  const pane = await rectOf(page, s.preview);
  await dragBy(page, centre(detail), pane.left + 6 - centre(detail).x, 0);
  const after = await settled(page, sel.node('two'));
  expect(Math.abs(after.left - two.left)).toBeLessThan(2);
  expect(Math.abs(after.top - two.top)).toBeLessThan(2);
});

test('a node dropped after scrolling during the drag is under the pointer', async ({ page }) => {
  await page.setViewportSize({ width: 760, height: 500 });
  await openEditor(page, manual.replace('0,220', '0,1200'));
  await zoomControl(page, '100%');
  await page.locator(s.preview).evaluate((pane) => { pane.scrollTop = 0; });
  const from = centre(await settled(page, sel.node('idea')));
  const scrolled = () => page.locator(s.preview).evaluate((pane) => pane.scrollTop);

  await dragBy(page, from, 20, 30, { drop: false });
  await page.mouse.wheel(0, 300);
  await expect.poll(scrolled).toBe(300);
  await page.mouse.move(from.x + 30, from.y + 60);
  const outline = centre(await rectOf(page, s.cargo));
  expect(Math.abs(outline.y - from.y - 60)).toBeLessThan(3);
  await page.mouse.up();

  const after = centre(await settled(page, sel.node('idea')));
  expect(Math.abs(after.x - from.x - 30)).toBeLessThan(3);
  expect(Math.abs(after.y - from.y - 60)).toBeLessThan(3);
});

test('a new node gets a position', async ({ page }) => {
  await openEditor(page, manual);
  await page.locator(sel.node('detail')).click({ button: 'right' });
  await page.locator(s.menuItem, { hasText: 'Add successor' }).click();
  await expect.poll(async () => ((await vglText(page)).match(/node /g) ?? []).length).toBe(6);
  expect((await vglText(page)).match(/position:/g)).toHaveLength(6);
});

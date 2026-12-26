// Where a tree's loop is drawn as closing is chosen on the link itself (ADR-0042).
// What only a browser shows is the whole trip: the row on that link, the marker
// moving there, and the way back.

import { test, expect } from '@playwright/test';
import { s, openEditor, vglText } from '../helpers/editor.js';

const tree = `vgraph t: CRT "Demo" {
  node x: Changeable "Start";
  node a: IntermediateEffect "First";
  node b: UndesirableEffect "Second";
  edge x -> a;
  edge a -> b "onwards";
  edge b -> a "back";
}`;

const item = (page, name) => page.locator(s.menuItem, { hasText: name });
const rightClickLabel = (page, text) =>
  page.locator(`${s.anyEdge} text`, { hasText: text }).click({ button: 'right' });
const backLink = (page) => page.locator(s.anyEdge, { has: page.locator('path[stroke-width="3"]') });

test('the author moves the back link and hands the choice back', async ({ page }) => {
  await openEditor(page, tree);
  await expect(page.locator('.loop-indicator')).toHaveCount(1);
  await expect(backLink(page)).toContainText('back');

  await rightClickLabel(page, 'onwards');
  await item(page, 'Make this the back link').click();
  await expect(backLink(page)).toContainText('onwards');
  expect(await vglText(page)).toContain('backLink: true');

  await rightClickLabel(page, 'onwards');
  await item(page, 'Let Vithanco choose the back link').click();
  await expect(backLink(page)).toContainText('back');
  expect(await vglText(page)).not.toContain('backLink');
});

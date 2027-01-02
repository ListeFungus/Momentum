import assert from 'node:assert/strict';
import test from 'node:test';
import { publicPage, renderPage } from '../privacy/render.mjs';

const email = 'contact+test@example.org';

test('Im Kontaktbereich stehen nur App-Name und freigegebenes Postfach', () => {
  const page = publicPage({ email });
  assert.ok(page.includes('<address>Upgear Momentum<br><a href="mailto:' +
    email + '">' + email + '</a></address>'));
  assert.doesNotMatch(page, /{{|Lokaler Entwurf|\.invalid|<script\b/i);
  assert.match(renderPage(), /Lokaler Entwurf/);
  for (const contact of [
    null, {}, { email: '' }, { email: 'test@example.INVALID' },
    { email: 'test@example.org?cc=extra@example.org' },
    { email, name: 'Privat' }, { email, address: 'Privat' },
  ]) assert.throws(() => publicPage(contact));
});

test('Das Löschziel ist ohne Anmeldung direkt erreichbar und bereitet nur eine Mail vor', () => {
  const page = publicPage({ email });
  assert.match(page, /href="#konto-loeschen"/);
  const section = page.match(/<section id="konto-loeschen"[^>]*>([\s\S]+?)<\/section>/)[1];
  const links = [...section.matchAll(/href="(mailto:[^"]+)"/g)];
  assert.equal(links.length, 2);
  for (const [, href] of links) {
    const uri = new URL(href.replaceAll('&amp;', '&'));
    assert.equal(uri.pathname, email);
    assert.deepEqual([...uri.searchParams.keys()], ['subject', 'body']);
    assert.equal(uri.searchParams.get('subject'), 'Upgear Momentum – Konto löschen');
    assert.match(uri.searchParams.get('body'), /Konto und die zugehörigen Daten/);
  }
  assert.doesNotMatch(section, /<form\b|<input\b/i);
});

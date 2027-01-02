import { mkdir, readdir, readFile, writeFile } from 'node:fs/promises';
import { fileURLToPath, pathToFileURL } from 'node:url';

// Only render local files. The explicit Firebase deployment is a separate step.
const template = await readFile(new URL('datenschutz.html', import.meta.url), 'utf8');
const draft = new URL('../../../releases/play/entwuerfe/', import.meta.url);
const hosting = new URL('../../../build/play-privacy/', import.meta.url);
const escape = text => text.replaceAll('&', '&amp;').replaceAll('<', '&lt;')
  .replaceAll('>', '&gt;').replaceAll('"', '&quot;').replaceAll("'", '&#39;');

export function renderPage({ name = '', address = '', email = '' } = {}, preview = true) {
  const valid = /^[a-z0-9._+-]+@[a-z0-9.-]+\.[a-z]{2,}$/i.test(email);
  if (email && !valid) throw new Error('Die Kontaktadresse ist ungültig.');
  if (!preview && (!valid || /\.invalid$/i.test(email) || !name.trim())) {
    throw new Error('Betreiber und erreichbare Kontaktadresse fehlen.');
  }
  const recipient = email || 'kontakt@example.invalid';
  const subject = encodeURIComponent('Upgear Momentum – Konto löschen');
  const body = encodeURIComponent('Bitte löscht mein Upgear-Momentum-Konto und die zugehörigen Daten. Bitte bestätigt mir die Löschung per E-Mail.');
  const fields = {
    draft: preview ? '<span class="draft">Lokaler Entwurf' +
      (email ? '' : ' · Beispieladresse ohne Empfang') + '</span>' : '',
    operator: escape(name.trim() || '[Vor- und Nachname oder verantwortliche Organisation]'),
    address: address.trim() ? escape(address.trim()).replace(/\r?\n/g, '<br>') + '<br>' : '',
    email: escape(recipient),
    deleteMail: escape('mailto:' + recipient + '?subject=' + subject + '&body=' + body),
  };
  return template.replace(/{{(\w+)}}/g, (_, key) => {
    if (!Object.hasOwn(fields, key)) throw new Error('Unbekanntes Feld: ' + key);
    return fields[key];
  });
}

// The private test only publishes the app title and one support mailbox.
export function publicPage(contact) {
  if (!contact || Object.keys(contact).join() !== 'email' || typeof contact.email !== 'string') {
    throw new Error('Das öffentliche Kontaktprofil darf nur das Feld email enthalten.');
  }
  const html = renderPage({ name: 'Upgear Momentum', email: contact.email }, false);
  if (/{{|\.invalid\b|Lokaler Entwurf|Beispieladresse/.test(html)) {
    throw new Error('Die Seite enthält noch Entwurfsangaben.');
  }
  return html;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const prepare = process.argv[2] === '--hosting';
  const contactFile = process.argv[prepare ? 3 : 2];
  const contact = contactFile ? JSON.parse(await readFile(contactFile, 'utf8')) : {};
  const html = prepare ? publicPage(contact) : renderPage(contact);
  const folder = prepare ? hosting : draft;
  await mkdir(folder, {recursive: true});
  if (prepare && (await readdir(folder, {withFileTypes: true})).some(
    entry => entry.name !== 'datenschutz.html' || !entry.isFile()
  )) throw new Error('Zusätzliche Dateien im Hosting-Ordner gefunden.');
  const output = new URL('datenschutz.html', folder);
  await writeFile(output, html, 'utf8');
  console.log(fileURLToPath(output));
}

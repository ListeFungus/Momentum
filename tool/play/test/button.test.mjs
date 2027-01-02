import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { win32 } from 'node:path';
import { runInNewContext } from 'node:vm';

const source = readFileSync(new URL('../vscode/extension.cjs', import.meta.url), 'utf8');

function fakeEditor({ ready = true, publisher = true, trusted = true, dirty = false, choice, project = true } = {}) {
  const button = { show() { this.visible = true; } };
  const folder = { uri: { scheme: 'file', fsPath: 'C:\\Flutter Apps\\Momentum' } };
  const result = { button, tasks: [], dialogs: [], warnings: [] };
  const vscode = {
    workspace: {
      workspaceFolders: [folder], isTrusted: trusted, getWorkspaceFolder: () => folder,
      textDocuments: [{ isDirty: dirty }],
    },
    window: {
      createStatusBarItem: () => button,
      showInformationMessage: async (_, settings, ...actions) => {
        if (settings) result.dialogs.push({ settings, actions });
        return actions.includes(choice) ? choice : undefined;
      },
      showWarningMessage: msg => result.warnings.push(msg),
      showErrorMessage: msg => assert.fail(msg),
    },
    commands: {
      registerCommand(_, fn) { result.click = fn; },
      executeCommand() {},
    },
    tasks: {
      executeTask(task) {
        const execution = { task };
        result.tasks.push(execution);
        return execution;
      },
      onDidEndTaskProcess(fn) { result.done = fn; },
    },
    Task: class {
      constructor(definition, scope, label, name, execution) {
        Object.assign(this, { definition, scope, label, name, execution });
      }
    },
    ProcessExecution: class {
      constructor(command, args, options) { Object.assign(this, { command, args, options }); }
    },
    TaskPanelKind: {}, TaskRevealKind: {}, StatusBarAlignment: {},
  };
  const modules = {
    vscode, 'node:path': win32,
    'node:fs': {
      existsSync: file => project && (file.startsWith(folder.uri.fsPath)
        || (ready && (publisher || !file.endsWith('publisher.json')))),
      readFileSync: () => JSON.stringify({ packageName: ready ? 'invalid.local.test' : null }),
    },
  };
  const exports = {};
  runInNewContext(source, {
    exports, require: id => modules[id],
    process: { platform: 'win32', env: { LOCALAPPDATA: 'C:\\Local', SystemRoot: 'C:\\Windows' } },
  });
  exports.activate({ subscriptions: [] });
  return result;
}

test('no button outside Momentum or in an untrusted window', () => {
  assert.equal(fakeEditor({ trusted: false }).button.visible, undefined);
  assert.equal(fakeEditor({ project: false }).button.visible, undefined);
});

test('missing setup only offers a local check and instructions', async () => {
  const editor = fakeEditor({ ready: false, choice: 'Einrichtung prüfen' });
  assert.equal(editor.button.visible, true);
  assert.equal(editor.tasks.length, 0);
  await editor.click();
  assert.deepEqual(editor.dialogs[0].actions, ['Einrichtung prüfen', 'Anleitung']);
  assert.equal(editor.tasks[0].task.definition.action, 'Status');
});

test('cancel and unsaved changes stop before running a command', async () => {
  for (const editor of [fakeEditor(), fakeEditor({ dirty: true, choice: 'Intern veröffentlichen' })]) {
    await editor.click();
    assert.equal(editor.tasks.length, 0);
  }
});

test('bundle action never publishes', async () => {
  const editor = fakeEditor({ choice: 'Nur Bundle bauen' });
  await editor.click();
  assert.equal(editor.tasks[0].task.definition.action, 'Bundle');
});

test('ohne Play-Profil bleibt nur der lokale Build verfügbar', async () => {
  const editor = fakeEditor({ publisher: false, choice: 'Intern veröffentlichen' });
  await editor.click();
  assert.deepEqual(editor.dialogs[0].actions, ['Nur Bundle bauen', 'Einrichtung prüfen', 'Anleitung']);
  assert.equal(editor.tasks.length, 0);
});

test('explicit confirmation starts one task with the visible destination and no terminal focus', async () => {
  const editor = fakeEditor({ choice: 'Intern veröffentlichen' });
  const initial = editor.button.text;
  await editor.click();
  await editor.click();
  assert.equal(editor.dialogs[0].settings.modal, true);
  assert.equal(editor.tasks.length, 1);
  const [execution] = editor.tasks;
  const { task } = execution;
  assert.equal(task.presentationOptions.focus, false);
  assert.equal(task.definition.action, 'Publish');
  assert.equal(task.execution.args.at(-1), 'invalid.local.test');
  assert.equal(task.execution.options.cwd, 'C:\\Flutter Apps\\Momentum');
  editor.done({ execution, exitCode: 0 });
  assert.equal(editor.button.text, initial);
});

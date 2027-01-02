const vscode = require('vscode');
const fs = require('node:fs');
const path = require('node:path');

exports.activate = function activate(context) {
  if (process.platform !== 'win32' || !vscode.workspace.isTrusted) return;
  const folders = (vscode.workspace.workspaceFolders || []).filter(folder => {
    if (folder.uri.scheme !== 'file') return false;
    const root = folder.uri.fsPath;
    return fs.existsSync(path.join(root, 'tool/play/target.json')) &&
      fs.existsSync(path.join(root, 'tool/play/release.ps1')) &&
      fs.existsSync(path.join(root, 'lib/core/firebase/momentum_firebase.dart'));
  });
  if (folders.length !== 1) return;
  const folder = folders[0];
  const root = folder.uri.fsPath;
  const targetFile = path.join(root, 'tool/play/target.json');
  const label = '$(cloud-upload) Play · Intern';
  const button = vscode.window.createStatusBarItem('momentum.play', vscode.StatusBarAlignment.Left, 45);
  button.name = 'Momentum – Interner Play-Test';
  button.text = label;
  button.command = 'momentum.internalPlay';
  button.tooltip = 'Momentum für den internen Test prüfen, bauen oder veröffentlichen';
  let running;
  let selecting = false;
  const command = vscode.commands.registerCommand(button.command, async () => {
    if (running) return vscode.window.showInformationMessage('Die Play-Aufgabe läuft bereits.');
    if (selecting) return;
    selecting = true;
    try {
      const target = JSON.parse(fs.readFileSync(targetFile, 'utf8')).packageName;
      const home = path.join(process.env.LOCALAPPDATA, 'Momentum', 'Play');
      const exists = name => fs.existsSync(path.join(home, name));
      const ready = target && exists('google-services.json') && exists('upload.p12') && exists('password.xml');
      const actions = [];
      if (ready && exists('publisher.json')) actions.push('Intern veröffentlichen');
      if (ready) actions.push('Nur Bundle bauen');
      actions.push('Einrichtung prüfen', 'Anleitung');
      const chosen = await vscode.window.showInformationMessage(
        'Momentum · Interner Test', {
          modal: true,
          detail: ready
            ? target + '\nDie aktuelle lokale Version wird geprüft und signiert. Nur „Intern veröffentlichen“ lädt sie zu Google Play hoch und gibt sie für die Testgruppe frei.'
            : 'Zuerst die lokale Einrichtung prüfen. Es wird nichts an Google gesendet.',
        }, ...actions,
      );
      if (!chosen) return;
      if (chosen === 'Anleitung') {
        return vscode.commands.executeCommand('markdown.showPreview', vscode.Uri.file(path.join(root, 'docs/play-intern.md')));
      }
      const action = chosen === 'Intern veröffentlichen' ? 'Publish'
        : chosen === 'Nur Bundle bauen' ? 'Bundle' : 'Status';
      if (action !== 'Status' && vscode.workspace.textDocuments.some(doc =>
          doc.isDirty && vscode.workspace.getWorkspaceFolder(doc.uri)?.uri.fsPath === root)) {
        return vscode.window.showWarningMessage('Bitte zuerst die geänderten Momentum-Dateien speichern und dann erneut starten.');
      }
      const args = ['-NoProfile', '-ExecutionPolicy', 'RemoteSigned', '-File',
        path.join(root, 'tool/play/release.ps1'), '-Action', action];
      if (target && action !== 'Status') args.push('-ExpectedPackage', target);
      const shell = path.join(process.env.SystemRoot, 'System32/WindowsPowerShell/v1.0/powershell.exe');
      const task = new vscode.Task({ type: 'momentum-play', action }, folder,
        chosen, 'Momentum', new vscode.ProcessExecution(shell, args, { cwd: root }), []);
      task.presentationOptions = { reveal: vscode.TaskRevealKind.Always, focus: false, panel: vscode.TaskPanelKind.Dedicated, clear: true };
      running = await vscode.tasks.executeTask(task);
      button.text = '$(sync~spin) ' + chosen;
    } catch (error) {
      vscode.window.showErrorMessage('Play-Aufgabe konnte nicht starten. ' + error.message);
    } finally {
      selecting = false;
    }
  });
  const done = vscode.tasks.onDidEndTaskProcess(event => {
    if (running !== event.execution) return;
    const action = running.task.definition.action;
    running = undefined;
    button.text = label;
    if (event.exitCode !== 0) {
      vscode.window.showErrorMessage('Play-Aufgabe gestoppt. Details stehen im Terminal.');
    } else if (action === 'Publish') {
      vscode.window.showInformationMessage('Google Play hat den internen Release angenommen.');
    } else if (action === 'Bundle') {
      vscode.window.showInformationMessage('Signiertes Bundle liegt unter build/play. Kein Upload.');
    }
  });
  context.subscriptions.push(button, command, done);
  vscode.commands.executeCommand('setContext', 'momentum.playAvailable', true);
  button.show();
};

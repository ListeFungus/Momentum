#!/usr/bin/env python3
"""One-time GitHub setup for Momentum. No app files or issue bodies are changed.

Run with an authenticated GitHub CLI account that can administer the repo and
create Projects for ListeFungus. If needed: gh auth refresh -s project
Reruns reuse milestones, fields and project; existing project items are not reset.
"""
import json
import re
import subprocess

REPO = "ListeFungus/Momentum"
OWNER = "ListeFungus"
PROJECT = "Momentum – Development"
MILESTONES = {
    "M01": ("M01 – Stabilisierung", "Performance, Fehlerkorrekturen und Geräteabnahme."),
    "M02": ("M02 – Tasks & Habits Erweiterungen", "Ausgewählte Alltags- und Komfortverbesserungen; Umfang vor Umsetzung bestätigen."),
    "M03": ("M03 – Erster Store-Release", "Releasefähigkeit, Datenschutz, Distribution und Monetarisierungsentscheidung."),
    "M04": ("M04 – Cloud & Sync", "Konten, Firebase und Konfliktauflösung."),
    "M05": ("M05 – Workout Tracker MVP", "Erste nutzbare Trainingsversion."),
}

def gh(*args, parse=False):
    result = subprocess.run(["gh", *map(str, args)], check=True,
                            text=True, stdout=subprocess.PIPE)
    return json.loads(result.stdout) if parse else result.stdout.strip()

def label(name, color, description):
    gh("label", "create", name, "--repo", REPO, "--color", color,
       "--description", description, "--force")

def main():
    gh("auth", "status")
    labels = {
        "bug": ("d73a4a", "Fehler oder gemeldetes Fehlverhalten"),
        "improvement": ("1d76db", "Verbesserung einer vorhandenen Funktion"),
        "feature": ("0e8a16", "Neue Funktion"),
        "concept": ("7057ff", "Fachkonzept oder offene Produktentscheidung"),
        "technical": ("5319e7", "Technische Architektur oder Wartung"),
        "documentation": ("0075ca", "Dokumentation"),
        "needs-triage": ("fbca04", "Einordnung oder fachliche Prüfung erforderlich"),
        "needs-info": ("e99695", "Benötigt zusätzliche Informationen"),
        "ready-for-agent": ("0e8a16", "Spezifiziert und zur Agenten-Umsetzung freigegeben"),
        "ready-for-human": ("006b75", "Menschliche Umsetzung erforderlich"),
        "wontfix": ("ffffff", "Nicht zur Umsetzung vorgesehen"),
        "status: abnahme": ("f9d0c4", "Implementiert; Abnahme offen"),
        "status: backlog": ("cfd3d7", "Noch nicht eingeplant"),
        "epic": ("5319e7", "Übergeordnetes Issue für größere Arbeitspakete"),
        "priority: P0": ("b60205", "Kritisch / zuerst"),
        "priority: P1": ("d93f0b", "Hoch"),
        "priority: P2": ("fbca04", "Normal"),
        "priority: P3": ("c2e0c6", "Niedrig"),
    }
    for area in ("tasks-habits", "tracking", "analytics", "kalender", "projekte",
                 "workout", "diagnostik", "ui-ux", "performance", "datenbank-sync", "allgemein"):
        labels["area: " + area] = ("bfdadc", "Betroffener Bereich: " + area)
    for code, (title, _) in MILESTONES.items():
        labels["target: " + code] = ("c5def5", "Vorläufige Zielzuordnung: " + title)
    for name, (color, description) in labels.items():
        label(name, color, description)
    print("Labels eingerichtet.")

    current = gh("api", "repos/" + REPO + "/milestones?state=all&per_page=100", parse=True)
    by_title = {m["title"]: m for m in current}
    for code, (title, description) in MILESTONES.items():
        if title not in by_title:
            by_title[title] = gh("api", "--method", "POST", "repos/" + REPO + "/milestones",
                                 "-f", "title=" + title, "-f", "description=" + description, parse=True)
    issues = gh("issue", "list", "--repo", REPO, "--state", "open", "--limit", "500",
                "--json", "number,title,url,body,labels,milestone", parse=True)
    for issue in issues:
        names = {l["name"] for l in issue["labels"]}
        targets = [code for code in MILESTONES if "target: " + code in names]
        if len(targets) == 1 and not issue.get("milestone"):
            title = MILESTONES[targets[0]][0]
            gh("issue", "edit", issue["number"], "--repo", REPO, "--milestone", title)
        elif len(targets) > 1:
            print("Mehrere Ziel-Labels; manuell prüfen:", issue["number"])
    print("Milestones eingerichtet und vorhandene Zielzuordnungen übernommen.")

    projects = gh("project", "list", "--owner", OWNER, "--limit", "100", "--format", "json", parse=True)
    matches = [p for p in projects["projects"] if p["title"] == PROJECT]
    if len(matches) > 1:
        raise RuntimeError("Mehrere gleichnamige Projects; bitte manuell bereinigen.")
    project = matches[0] if matches else gh("project", "create", "--owner", OWNER,
                                            "--title", PROJECT, "--format", "json", parse=True)
    number, project_id = project["number"], project["id"]
    gh("project", "link", number, "--owner", OWNER, "--repo", REPO)
    fields = {
        "Priorität": ["P0", "P1", "P2", "P3", "Unbewertet"],
        "Aufwand": ["XS", "S", "M", "L", "XL", "Offen"],
        "Bearbeitungsstand": ["Backlog", "In Planung", "Umsetzungsbereit",
                              "In Umsetzung", "Bereit zur Abnahme", "Abgeschlossen"],
    }
    def get_fields():
        return {f["name"]: f for f in gh("project", "field-list", number, "--owner", OWNER,
                                         "--limit", "100", "--format", "json", parse=True)["fields"]}
    known = get_fields()
    for name, options in fields.items():
        if name not in known:
            gh("project", "field-create", number, "--owner", OWNER, "--name", name,
               "--data-type", "SINGLE_SELECT", "--single-select-options", ",".join(options))
    known = get_fields()
    def set_value(item_id, field, value):
        f = known[field]
        options = {o["name"]: o["id"] for o in f["options"]}
        if value not in options:
            raise RuntimeError("Projektfeld hat nicht die erwartete Option: " + field + " / " + value)
        gh("project", "item-edit", "--id", item_id, "--project-id", project_id,
           "--field-id", f["id"], "--single-select-option-id", options[value])
    existing = gh("project", "item-list", number, "--owner", OWNER, "--limit", "1000",
                  "--format", "json", parse=True)
    urls = {i.get("content", {}).get("url") for i in existing["items"] if i.get("content")}
    for issue in sorted(issues, key=lambda i: i["number"]):
        if issue["url"] in urls:
            continue
        names = {l["name"] for l in issue["labels"]}
        priorities = [p for p in ("P0", "P1", "P2", "P3") if "priority: " + p in names]
        p = priorities[0] if len(priorities) == 1 else "Unbewertet"
        # Only unambiguous single sizes are carried over, ranges remain unestimated.
        m = re.search(r"· Aufwand (XS|S|M|L|XL)(?=\s|\(|·|$)", issue["body"])
        effort = m.group(1) if m else "Offen"
        status = "Bereit zur Abnahme" if "status: abnahme" in names else "Backlog"
        item = gh("project", "item-add", number, "--owner", OWNER, "--url", issue["url"],
                  "--format", "json", parse=True)
        for field, value in (("Priorität", p), ("Aufwand", effort), ("Bearbeitungsstand", status)):
            set_value(item["id"], field, value)
        print("Projekt-Import:", issue["number"])
    print("Project:", project.get("url") or "Projekt-Nr. " + str(number))
    print("Manuell: Standard-Status ausblenden; Board nach Bearbeitungsstand gruppieren.")
    print("Ansichten: Übersicht, Fehler, Verbesserungen, Features, Konzepte, aktuelle Version, Kanban, Roadmap.")
    print("Auto-add für neue Repository-Issues und Abschluss-Workflow bei Bedarf konfigurieren.")

if __name__ == "__main__":
    main()

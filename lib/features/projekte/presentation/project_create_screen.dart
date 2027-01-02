import 'package:flutter/material.dart';
import 'widgets/category_picker.dart';
import 'package:momentum/core/theme/momentum_theme.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';
import '../data/project_goals.dart';
import 'project_goal_editor.dart';
import 'package:momentum/features/projekte/presentation/widgets/project_color_picker.dart';
import 'package:momentum/features/projekte/presentation/widgets/task_assignment_section.dart';

class ProjectCreateScreen extends StatefulWidget {
  const ProjectCreateScreen({
    required this.repository,
    this.category = false,
    this.initialCategoryId,
    super.key,
  });

  final ProjectRepository repository;
  final bool category;
  final String? initialCategoryId;

  @override
  State<ProjectCreateScreen> createState() => _ProjectCreateScreenState();
}

class _ProjectCreateScreenState extends State<ProjectCreateScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final Set<String> _selectedTaskIds = {};
  ProjectGoalPlan _plan = const ProjectGoalPlan();

  String _selectedColorHex = projectColorOptions.first;
  bool _isSaving = false;
  bool get _category => widget.category;
  late String? _categoryId = widget.initialCategoryId;
  bool _private = false;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _createProject() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      await widget.repository.createProject(
        name: _nameController.text,
        description: _descriptionController.text,
        colorHex: _selectedColorHex,
        taskIds: _selectedTaskIds,
        goalPlan: _plan,
        isCategory: _category,
        categoryId: _categoryId,
        isPrivate: _private,
      );

      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is GoalProblem
                  ? error.message
                  : 'Speichern fehlgeschlagen.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_category ? 'Kategorie hinzufügen' : 'Projekt hinzufügen'),
      ),
      body: SafeArea(
        child: StreamBuilder<List<Aufgabe>>(
          stream: widget.repository.watchAssignableTasks(),
          builder: (context, snapshot) {
            return SingleChildScrollView(
              padding: MomentumSpacing.formInsets(context),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _nameController,
                      autofocus: true,
                      decoration: InputDecoration(
                        labelText: _category ? 'Kategoriename' : 'Projektname',
                        hintText:
                            _category
                                ? 'Zum Beispiel Gesundheit'
                                : 'Wie heißt dein neues Projekt?',
                        border: OutlineInputBorder(),
                      ),
                      textInputAction: TextInputAction.next,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return _category
                              ? 'Bitte gib einen Kategorienamen ein.'
                              : 'Bitte gib einen Projektnamen ein.';
                        }

                        return null;
                      },
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _descriptionController,
                      decoration: const InputDecoration(
                        labelText: 'Beschreibung',
                        alignLabelWithHint: true,
                        border: OutlineInputBorder(),
                      ),
                      minLines: 4,
                      maxLines: 8,
                    ),
                    const SizedBox(height: 28),
                    StreamBuilder<List<Project>>(
                      stream: widget.repository.watchProjects(),
                      builder: (context, projectSnapshot) {
                        return ProjectColorPicker(
                          selectedColorHex: _selectedColorHex,
                          usedColorHexes:
                              projectSnapshot.data
                                  ?.map((project) => project.colorHex)
                                  .toSet() ??
                              const {},
                          enabled: !_isSaving,
                          onChanged: (colorHex) {
                            setState(() {
                              _selectedColorHex = colorHex;
                            });
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 28),
                    if (!_category) ...[
                      CategoryPicker(
                        repository: widget.repository,
                        value: _categoryId,
                        isPrivate: _private,
                        enabled: !_isSaving,
                        onChanged: (v) => setState(() => _categoryId = v),
                        onPrivate: (v) => setState(() => _private = v),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.flag_outlined),
                        title: const Text('Projektziele'),
                        subtitle: Text(
                          _plan.goals.isEmpty
                              ? 'Optional · Ziele festlegen'
                              : _plan.goals.map((g) => g.title).join(' · '),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap:
                            _isSaving
                                ? null
                                : () async {
                                  final plan =
                                      await Navigator.push<ProjectGoalPlan>(
                                        context,
                                        MaterialPageRoute(
                                          builder:
                                              (_) => ProjectGoalEditor(
                                                repository: widget.repository,
                                                initial: _plan,
                                                assigned: _selectedTaskIds,
                                              ),
                                        ),
                                      );
                                  if (mounted && plan != null) {
                                    setState(() => _plan = plan);
                                  }
                                },
                      ),
                      const SizedBox(height: 20),
                    ],
                    TaskAssignmentSection(
                      tasks: snapshot.data ?? const [],
                      selectedTaskIds: _selectedTaskIds,
                      onTaskChanged: (taskId, selected) {
                        setState(() {
                          selected
                              ? _selectedTaskIds.add(taskId)
                              : _selectedTaskIds.remove(taskId);
                        });
                      },
                    ),
                    const SizedBox(height: 32),
                    FilledButton.icon(
                      onPressed: _isSaving ? null : _createProject,
                      icon: const Icon(Icons.save_outlined),
                      label: Text(
                        _isSaving
                            ? 'Wird gespeichert...'
                            : _category
                            ? 'Kategorie speichern'
                            : 'Projekt speichern',
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

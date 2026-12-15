import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/l10n/generated/app_localizations.dart';
import '../../data/models/recap_project.dart';
import '../../data/models/scene.dart';
import '../../data/services/app_state.dart';
import '../recap/recap_editor_page.dart';
import '../settings/settings_page.dart';

class RecentPage extends StatelessWidget {
  const RecentPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.recents),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsPage()),
            ),
          ),
        ],
      ),
      body: state.recentProjects.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.movie_creation_outlined, size: 64, color: Colors.grey),
                  const SizedBox(height: 12),
                  Text(l10n.noProjects, style: const TextStyle(color: Colors.grey)),
                ],
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 0.8,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: state.recentProjects.length + 1,
              itemBuilder: (c, i) => i == 0
                  ? _NewProjectCard(onTap: () => _createNew(context))
                  : _ProjectCard(
                      project: state.recentProjects[i - 1],
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => RecapEditorPage(
                            project: state.recentProjects[i - 1],
                          ),
                        ),
                      ),
                    ),
            ),
    );
  }

  Future<void> _createNew(BuildContext context) async {
    final result = await FilePicker.platform.pickFiles(type: FileType.video);
    if (result == null || result.files.isEmpty) return;
    final path = result.files.single.path;
    if (path == null) return;

    final project = RecapProject(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      movieTitle: result.files.single.name,
      sourcePath: path,
      scenes: [Scene(src: path, start: 0, duration: 60)],
    );

    if (!context.mounted) return;
    context.read<AppState>().addProject(project);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => RecapEditorPage(project: project)),
    );
  }
}

class _NewProjectCard extends StatelessWidget {
  final VoidCallback onTap;
  const _NewProjectCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: Colors.blue, width: 2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add, size: 48, color: Colors.blue),
            SizedBox(height: 8),
            Text('New Project', style: TextStyle(color: Colors.blue)),
          ],
        ),
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  final RecapProject project;
  final VoidCallback onTap;
  const _ProjectCard({required this.project, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.grey[200],
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Expanded(
              child: Icon(Icons.movie, size: 56, color: Colors.grey),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                project.movieTitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

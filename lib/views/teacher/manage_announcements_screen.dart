import 'package:flutter/material.dart';

import '../../models/announcement.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_data_scope.dart';
import '../../services/firestore_service.dart';
import '../../services/mock_data_service.dart';
import '../shared/firestore_status_panel.dart';
import '../theme/app_theme.dart';
import 'teacher_widgets.dart';

class ManageAnnouncementsScreen extends StatefulWidget {
  const ManageAnnouncementsScreen({super.key});

  @override
  State<ManageAnnouncementsScreen> createState() =>
      _ManageAnnouncementsScreenState();
}

class _ManageAnnouncementsScreenState extends State<ManageAnnouncementsScreen> {
  static const _categories = ['All', 'Exams', 'Events', 'Holidays'];
  final _searchController = TextEditingController();
  String _selectedCategory = 'All';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    FirestoreDataScope.watch(context);
    final classId = AuthService.teacherClassId;
    final allItems = MockDataService.announcements
        .where((item) => item.classId == classId && classId != null)
        .toList();
    final query = _searchController.text.trim().toLowerCase();
    final items = allItems.where((announcement) {
      final matchesCategory =
          _selectedCategory == 'All' ||
          announcement.category == _selectedCategory;
      final matchesQuery =
          query.isEmpty ||
          announcement.title.toLowerCase().contains(query) ||
          announcement.body.toLowerCase().contains(query);
      return matchesCategory && matchesQuery;
    }).toList()..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    final publishedCount = allItems
        .where((announcement) => announcement.isPublished)
        .length;
    final draftCount = allItems
        .where((announcement) => !announcement.isPublished)
        .length;

    return TeacherPageScaffold(
      title: 'Manage Announcements',
      floatingActionButton: FloatingActionButton.extended(
        onPressed: classId == null
            ? () => ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Assign a class before creating announcements.',
                  ),
                ),
              )
            : () => _createAnnouncement(classId),
        backgroundColor: AppTheme.primaryTeal,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Create Announcement'),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          MediaQuery.sizeOf(context).width < 360 ? 14 : 18,
          12,
          MediaQuery.sizeOf(context).width < 360 ? 14 : 18,
          90,
        ),
        children: [
          const FirestoreStatusPanel(collection: 'announcements'),
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 360;
              final count = compact ? 2 : 3;
              final width =
                  (constraints.maxWidth - (count - 1) * 8) / count;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(
                    width: width,
                    child: _AnnouncementStat(
                      label: 'Total',
                      value: '${allItems.length}',
                      color: AppTheme.deepNavy,
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _AnnouncementStat(
                      label: 'Published',
                      value: '$publishedCount',
                      color: AppTheme.primaryTeal,
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _AnnouncementStat(
                      label: 'Drafts',
                      value: '$draftCount',
                      color: const Color(0xFFE29A27),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search announcements',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: _categories
                .map(
                  (category) => TeacherFilterPill(
                    label: category,
                    selected: _selectedCategory == category,
                    onTap: () => setState(() => _selectedCategory = category),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 12),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No announcements match the current filters.',
                textAlign: TextAlign.center,
              ),
            )
          else
            ...items.map(
              (announcement) => _AnnouncementItem(
                announcement: announcement,
                onTap: () => _showAnnouncement(context, announcement),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _createAnnouncement(String classId) async {
    final announcement = await showDialog<Announcement>(
      context: context,
      builder: (_) => _CreateAnnouncementDialog(classId: classId),
    );
    if (announcement != null && mounted) setState(() {});
  }

  void _showAnnouncement(BuildContext context, Announcement announcement) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(announcement.title),
        content: Text(
          '${announcement.body}\n\n${announcement.category} · ${announcement.isPublished ? 'Published' : 'Draft'}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _CreateAnnouncementDialog extends StatefulWidget {
  const _CreateAnnouncementDialog({required this.classId});

  final String classId;

  @override
  State<_CreateAnnouncementDialog> createState() =>
      _CreateAnnouncementDialogState();
}

class _CreateAnnouncementDialogState extends State<_CreateAnnouncementDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  String _category = 'Events';
  bool _isPublished = true;
  bool _isSaving = false;

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Create Announcement'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _titleController,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Title'),
                validator: _requiredValidator,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _bodyController,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Message'),
                validator: _requiredValidator,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: const [
                  DropdownMenuItem(value: 'Exams', child: Text('Exams')),
                  DropdownMenuItem(value: 'Events', child: Text('Events')),
                  DropdownMenuItem(value: 'Holidays', child: Text('Holidays')),
                ],
                onChanged: (category) {
                  if (category != null) setState(() => _category = category);
                },
              ),
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('Publish')),
                  ButtonSegment(value: false, label: Text('Draft')),
                ],
                selected: {_isPublished},
                onSelectionChanged: (selection) =>
                    setState(() => _isPublished = selection.first),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _isSaving ? null : _save,
          child: Text(
            _isSaving
                ? 'Saving...'
                : _isPublished
                ? 'Publish'
                : 'Save Draft',
          ),
        ),
      ],
    );
  }

  String? _requiredValidator(String? value) {
    if (value == null || value.trim().isEmpty) return 'This field is required';
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    Announcement? announcement;
    try {
      announcement = MockDataService.addAnnouncement(
        title: _titleController.text.trim(),
        body: _bodyController.text.trim(),
        category: _category,
        isPublished: _isPublished,
        author:
            AuthService.currentProfile?.name ?? MockDataService.teacher.name,
        classId: widget.classId,
        teacherId: AuthService.currentProfile?.id ?? MockDataService.teacher.id,
      );
      await FirestoreService.instance.saveAnnouncement(announcement);
      if (!mounted) return;
      Navigator.pop(context, announcement);
    } catch (error) {
      if (announcement != null) {
        MockDataService.announcements.removeWhere(
          (item) => item.id == announcement!.id,
        );
        MockDataService.notifyDataUpdated();
      }
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save announcement: $error')),
      );
    }
  }
}

class _AnnouncementStat extends StatelessWidget {
  const _AnnouncementStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Text(
              value,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: color),
            ),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _AnnouncementItem extends StatelessWidget {
  const _AnnouncementItem({required this.announcement, required this.onTap});

  final Announcement announcement;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final statusColor = announcement.isPublished
        ? AppTheme.primaryTeal
        : const Color(0xFFE29A27);
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: statusColor.withValues(alpha: 0.1),
          child: Icon(Icons.campaign_outlined, color: statusColor),
        ),
        title: Text(announcement.title),
        subtitle: Text(
          '${announcement.category} · ${announcement.isPublished ? 'Published' : 'Draft'}',
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}

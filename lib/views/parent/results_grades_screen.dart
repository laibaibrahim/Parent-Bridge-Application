import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../models/subject_result.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_data_scope.dart';
import '../../services/mock_data_service.dart';
import '../theme/app_theme.dart';
import '../shared/firestore_status_panel.dart';
import 'parent_widgets.dart';

class ResultsGradesScreen extends StatefulWidget {
  const ResultsGradesScreen({required this.onBackToDashboard, super.key});

  final VoidCallback onBackToDashboard;

  @override
  State<ResultsGradesScreen> createState() => _ResultsGradesScreenState();
}

class _ResultsGradesScreenState extends State<ResultsGradesScreen> {
  String _selectedTerm = 'Term 1';

  @override
  Widget build(BuildContext context) {
    FirestoreDataScope.watch(context);
    final student = AuthService.currentStudent;
    final results = MockDataService.subjectResults
        .where(
          (result) =>
              student != null &&
              result.studentId == student.id &&
              result.term == _selectedTerm,
        )
        .toList();
    final overall = results.isEmpty
        ? 0.0
        : results.fold<double>(0, (sum, result) => sum + result.percentage) /
              results.length;
    final grade = results.isEmpty
        ? '—'
        : MockDataService.gradeForScore(overall);
    final trendSpots = [
      for (final (index, term) in ['Term 1', 'Term 2'].indexed)
        if (MockDataService.subjectResults
            .where(
              (result) =>
                  result.studentId == student?.id && result.term == term,
            )
            .isNotEmpty)
          FlSpot(
            index.toDouble(),
            MockDataService.subjectResults
                    .where(
                      (result) =>
                          result.studentId == student?.id &&
                          result.term == term,
                    )
                    .fold<double>(0, (sum, result) => sum + result.percentage) /
                MockDataService.subjectResults
                    .where(
                      (result) =>
                          result.studentId == student?.id &&
                          result.term == term,
                    )
                    .length,
          ),
    ];

    return ParentPageScaffold(
      title: 'Results & Grades',
      leading: IconButton(
        tooltip: 'Back to dashboard',
        onPressed: widget.onBackToDashboard,
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      actions: const [
        Padding(
          padding: EdgeInsets.only(right: 16),
          child: Icon(Icons.bar_chart_outlined, color: AppTheme.primaryTeal),
        ),
      ],
      body: student == null
          ? const LinkedStudentMissingState()
          : ListView(
              padding: EdgeInsets.all(
                MediaQuery.sizeOf(context).width < 360 ? 14 : 20,
              ),
              children: [
                const FirestoreStatusPanel(collection: 'results'),
                DropdownButtonFormField<String>(
                  initialValue: _selectedTerm,
                  decoration: const InputDecoration(
                    labelText: 'Academic term',
                    prefixIcon: Icon(Icons.school_outlined),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Term 1', child: Text('Term 1')),
                    DropdownMenuItem(value: 'Term 2', child: Text('Term 2')),
                  ],
                  onChanged: (term) {
                    if (term != null) setState(() => _selectedTerm = term);
                  },
                ),
                const SizedBox(height: 16),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final aggregate = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Overall Aggregate',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${overall.round()}%',
                              style: Theme.of(context).textTheme.headlineLarge,
                            ),
                            Text(
                              'Grade $grade',
                              style: const TextStyle(
                                color: AppTheme.primaryTeal,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        );
                        final classRank = Column(
                          children: [
                            Text(
                              'Class Rank',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '—',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const Text(
                              'Not available',
                              style: TextStyle(color: AppTheme.primaryTeal),
                            ),
                          ],
                        );
                        if (constraints.maxWidth < 340) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              aggregate,
                              const Divider(height: 24),
                              classRank,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: aggregate),
                            Container(
                              width: 1,
                              height: 66,
                              color: AppTheme.border,
                            ),
                            Expanded(child: classRank),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const ParentSectionHeading(title: 'Subject-wise Results'),
                const SizedBox(height: 8),
                if (results.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'No results are available for this term yet.',
                      textAlign: TextAlign.center,
                    ),
                  )
                else
                  ...results.map(
                    (result) => _SubjectResultCard(result: result),
                  ),
                const SizedBox(height: 16),
                const ParentSectionHeading(title: 'Performance Trend'),
                const SizedBox(height: 8),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 18, 18, 14),
                    child: SizedBox(
                      height: 210,
                      child: trendSpots.isEmpty
                          ? const Center(
                              child: Text(
                                'No performance trend is available yet.',
                              ),
                            )
                          : LineChart(
                              LineChartData(
                                minY: 0,
                                maxY: 100,
                                gridData: FlGridData(
                                  show: true,
                                  drawVerticalLine: false,
                                  horizontalInterval: 25,
                                  getDrawingHorizontalLine: (value) => FlLine(
                                    color: AppTheme.border,
                                    strokeWidth: 1,
                                  ),
                                ),
                                borderData: FlBorderData(show: false),
                                titlesData: FlTitlesData(
                                  topTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false),
                                  ),
                                  rightTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false),
                                  ),
                                  leftTitles: AxisTitles(
                                    sideTitles: SideTitles(
                                      showTitles: true,
                                      reservedSize: 32,
                                      interval: 25,
                                      getTitlesWidget: (value, meta) => Text(
                                        '${value.toInt()}',
                                        style: const TextStyle(
                                          color: Color(0xFF98A2B3),
                                          fontSize: 10,
                                        ),
                                      ),
                                    ),
                                  ),
                                  bottomTitles: AxisTitles(
                                    sideTitles: SideTitles(
                                      showTitles: true,
                                      getTitlesWidget: (value, meta) {
                                        const terms = ['T1', 'T2', 'T3', 'T4'];
                                        final index = value.toInt();
                                        if (index < 0 ||
                                            index >= terms.length) {
                                          return const SizedBox.shrink();
                                        }
                                        return Padding(
                                          padding: const EdgeInsets.only(
                                            top: 8,
                                          ),
                                          child: Text(
                                            terms[index],
                                            style: const TextStyle(
                                              color: Color(0xFF667085),
                                              fontSize: 11,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                lineBarsData: [
                                  LineChartBarData(
                                    spots: trendSpots,
                                    isCurved: true,
                                    color: AppTheme.primaryTeal,
                                    barWidth: 3,
                                    dotData: const FlDotData(show: true),
                                    belowBarData: BarAreaData(
                                      show: true,
                                      color: AppTheme.primaryTeal.withValues(
                                        alpha: 0.1,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _SubjectResultCard extends StatelessWidget {
  const _SubjectResultCard({required this.result});

  final SubjectResult result;

  @override
  Widget build(BuildContext context) {
    final percentage = result.percentage;
    final color = percentage < 70
        ? const Color(0xFFD64545)
        : AppTheme.primaryTeal;
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    result.subject,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Text(
                  '${result.score.toInt()} / ${result.maxScore.toInt()}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(width: 10),
                Container(
                  width: 36,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    result.grade,
                    style: TextStyle(color: color, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: percentage / 100,
                minHeight: 6,
                color: color,
                backgroundColor: const Color(0xFFE7EEEF),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

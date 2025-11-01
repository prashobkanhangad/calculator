import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/api_service.dart';
import '../models/ai_suggestion.dart';
import '../models/submission.dart';
import '../models/winning_numbers.dart';
import '../config/api_config.dart';
import '../config/colors.dart';
import 'submission_screen.dart';
import 'winning_numbers_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final ApiService _api = ApiService();
  AISuggestion? _aiSuggestion;
  List<Submission> _userSubmissions = [];
  WinningNumbers? _winningNumbers;
  bool _isLoading = true;
  late DateTime _selectedDate;

  _DashboardScreenState() {
    // Initialize with today's date at midnight UTC to avoid timezone issues
    final now = DateTime.now();
    _selectedDate = DateTime.utc(now.year, now.month, now.day);
  }

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.toLocal(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: ColorScheme.dark(
              primary: AppColors.brightYellow,
              onPrimary: Colors.black,
              surface: AppColors.darkCharcoal,
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      // Create UTC date from the picked date components to avoid timezone shifting
      final selectedUtcDate = DateTime.utc(picked.year, picked.month, picked.day);
      if (selectedUtcDate != _selectedDate) {
        setState(() {
          _selectedDate = selectedUtcDate;
        });
        await _loadDashboardData();
      }
    }
  }

  String _getFormattedDate() {
    // Use UTC date components directly to avoid timezone shifting
    return '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoading = true);
    try {
      // Use selected date (UTC) to match backend
      final selectedDate = '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';

      
      // Load AI suggestions
      try {
        final aiResponse = await _api.get('${ApiConfig.aiSuggestions}?date=$selectedDate');

        if (aiResponse.statusCode == 200) {
          final jsonData = jsonDecode(aiResponse.body);
          _aiSuggestion = AISuggestion.fromJson(jsonData);

        }
      } catch (e) {

      }
      
      // Load user's submissions for selected date using start_date and end_date
      try {
        final apiUrl = '${ApiConfig.submissions}?start_date=$selectedDate&end_date=$selectedDate&limit=1000';

        final submissionResponse = await _api.get(apiUrl);

        if (submissionResponse.statusCode == 200) {
          final List<dynamic> data = jsonDecode(submissionResponse.body);

          setState(() {
            _userSubmissions = data.map((json) {
              try {
                return Submission.fromJson(json);
              } catch (e) {


                return null;
              }
            }).whereType<Submission>().toList();

          });
        } else {


        }
      } catch (e) {


      }
      
      // Load winning numbers for selected date
      try {
        // Try to get winning numbers for the selected date
        final winningResponse = await _api.get('${ApiConfig.winners}?date=$selectedDate&page=1&limit=1');

        if (winningResponse.statusCode == 200) {
          final Map<String, dynamic> data = jsonDecode(winningResponse.body);
          final List<dynamic> winners = data['winners'] ?? [];
          if (winners.isNotEmpty) {
            _winningNumbers = WinningNumbers.fromJson(winners[0]);

          } else {
            _winningNumbers = null;

          }
        }
      } catch (e) {

        _winningNumbers = null;
      }
    } catch (e) {


    } finally {
      setState(() => _isLoading = false);
    }
  }

  bool _isWinner(String submissionNumber) {
    if (_winningNumbers == null) return false;
    return _winningNumbers!.numbers.any((win) => win.number == submissionNumber);
  }

  int? _getRank(String submissionNumber) {
    if (_winningNumbers == null) return null;
    final winningNumber = _winningNumbers!.numbers.firstWhere(
      (win) => win.number == submissionNumber,
      orElse: () => WinningNumber(rank: 0, number: ''),
    );
    return winningNumber.rank > 0 ? winningNumber.rank : null;
  }

  void _redirectByRole() {
    final user = AuthService().currentUser;
    if (user != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (user.role == 'master_admin') {
          Navigator.pushReplacementNamed(context, '/master-admin');
        } else if (user.role == 'admin') {
          Navigator.pushReplacementNamed(context, '/admin');
        }
      });
    }
  }

  Map<String, Map<String, dynamic>> _getGroupedSubmissions() {
    Map<String, Map<String, dynamic>> grouped = {};
    
    for (var submission in _userSubmissions) {
      if (grouped.containsKey(submission.number)) {
        grouped[submission.number]!['count'] += submission.count;
      } else {
        grouped[submission.number] = {
          'count': submission.count,
          'isWinner': _isWinner(submission.number),
          'rank': _getRank(submission.number),
          'type': submission.submissionType,
        };
      }
    }
    
    return grouped;
  }

  Widget _buildSubmissionsTable() {

    final grouped = _getGroupedSubmissions();

    final entries = grouped.entries.toList();
    
    if (entries.isEmpty) {
      return const Center(
        child: Text(
          'No submissions yet today',
          style: TextStyle(color: Colors.white70),
        ),
      );
    }

    return Table(
      border: TableBorder.all(color: Colors.grey[700]!, width: 1),
      columnWidths: const {
        0: FlexColumnWidth(3),
        1: FlexColumnWidth(2),
        2: FlexColumnWidth(4),
        3: FlexColumnWidth(2.5),
      },
        children: [
          // Header row
          TableRow(
            decoration: BoxDecoration(color: AppColors.brightYellow.withOpacity(0.2)),
            children: [
              _buildTableHeader('Number'),
              _buildTableHeader('Count'),
              _buildTableHeader('Status'),
              _buildTableHeader('Amount'),
            ],
          ),
          // Data rows
          ...entries.map((entry) {
            final number = entry.key;
            final data = entry.value;
            final count = data['count'] as int;
            final isWinner = data['isWinner'] as bool;
            final rank = data['rank'] as int?;

            return TableRow(
              decoration: BoxDecoration(
                color: isWinner ? Colors.green.withOpacity(0.1) : AppColors.cardBackground,
              ),
              children: [
                _buildTableCell(
                  number,
                  isWinner ? Colors.green : AppColors.brightYellow,
                  FontWeight.bold,
                ),
                _buildTableCell(count.toString(), Colors.white, FontWeight.w600),
                _buildStatusCell(isWinner, rank),
                _buildTableCell('₹${count * 10}', Colors.green, FontWeight.w500),
              ],
            );
          }).toList(),
        ],
      );
  }

  Widget _buildTableHeader(String text) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.brightYellow,
          fontSize: 13,
          fontWeight: FontWeight.bold,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildTableCell(String text, Color color, FontWeight weight) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Text(
        text,
        style: TextStyle(color: color, fontSize: 13, fontWeight: weight),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildStatusCell(bool isWinner, int? rank) {
    if (isWinner && rank != null) {
      return Padding(
        padding: const EdgeInsets.all(6),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.green.withOpacity(0.5)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.star, color: Colors.green, size: 16),
                const SizedBox(width: 4),
                Text(
                  'Rank $rank',
                  style: const TextStyle(
                    color: Colors.green,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } else {
      return Padding(
        padding: const EdgeInsets.all(8),
        child: Center(
          child: Text(
            'Pending',
            style: TextStyle(
              color: Colors.grey[400],
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService().currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reel Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.exit_to_app),
            onPressed: () async {
              await AuthService().logout();
              if (mounted) {
                Navigator.pushReplacementNamed(context, '/calculator');
              }
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Welcome Card
                  SizedBox(
                    width: double.infinity,
                    child: Card(
                      color: AppColors.darkCharcoal,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Welcome, ${user?.name ?? "User"}!',
                              style: const TextStyle(
                                color: AppColors.brightYellow,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Submissions for ${_getFormattedDate()}: ${_userSubmissions.length}',
                              style: const TextStyle(color: Colors.white70, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),


                  // AI Suggestions Card
                  if (_aiSuggestion != null)
                    Card(
                      color: AppColors.darkCharcoal,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Today\'s AI Picks',
                              style: TextStyle(
                                color: AppColors.brightYellow,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _aiSuggestion!.suggestedNumbers
                                  .map((number) => ElevatedButton(
                                        onPressed: () async {
                                          final result = await Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => SubmissionScreen(
                                                preSelectedNumber: number,
                                                submissionType: 'auto',
                                              ),
                                            ),
                                          );
                                          // Reload data if submission was successful
                                          if (result == true) {
                                            _loadDashboardData();
                                          }
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.brightYellow,
                                          foregroundColor: Colors.black,
                                        ),
                                        child: Text(number),
                                      ))
                                  .toList(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),

                  // Quick Actions
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            final result = await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const SubmissionScreen(),
                              ),
                            );
                            // Reload data if submission was successful
                            if (result == true) {
                              _loadDashboardData();
                            }
                          },
                          icon: const Icon(Icons.add_circle),
                          label: const Text('Submit Number'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.brightYellow,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const WinningNumbersScreen(),
                              ),
                            );
                          },
                          icon: const Icon(Icons.emoji_events),
                          label: const Text('Winners'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.darkCharcoal,
                            foregroundColor: AppColors.brightYellow,
                            side: const BorderSide(color: AppColors.brightYellow),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Stats
                  Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          title: 'Today\'s Submissions',
                          value: _userSubmissions.fold<int>(0, (sum, submission) => sum + submission.count).toString(),
                          icon: Icons.list,
                          color: AppColors.brightYellow,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _StatCard(
                          title: 'Total Spent',
                          value: '₹${_userSubmissions.fold<int>(0, (sum, submission) => sum + submission.amount)}',
                          icon: Icons.account_balance_wallet,
                          color: AppColors.amberYellow,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Today's Submitted Numbers Card
                  Card(
                    color: AppColors.darkCharcoal,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Your Submissions',
                                style: TextStyle(
                                  color: AppColors.brightYellow,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => _selectDate(context),
                                icon: const Icon(Icons.calendar_today, size: 18),
                                label: Text(
                                  _getFormattedDate(),
                                  style: const TextStyle(fontSize: 12),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.brightYellow,
                                  side: const BorderSide(color: AppColors.brightYellow),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          _userSubmissions.isEmpty
                              ? Padding(
                                  padding: const EdgeInsets.all(16.0),
                                  child: Center(
                                    child: Text(
                                      'No submissions for ${_getFormattedDate()}',
                                      style: const TextStyle(color: Colors.white70),
                                    ),
                                  ),
                                )
                              : _buildSubmissionsTable(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.darkCharcoal,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 32),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              title,
              style: const TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubmissionBadge extends StatelessWidget {
  final String number;
  final bool isWinner;
  final int? rank;
  final String type;

  const _SubmissionBadge({
    required this.number,
    required this.isWinner,
    this.rank,
    required this.type,
  });

  @override
  Widget build(BuildContext context) {
    final backgroundColor = isWinner ? Colors.green : AppColors.brightYellow;
    final textColor = isWinner ? Colors.white : Colors.black;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isWinner ? Colors.green : Colors.transparent,
          width: 2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            number,
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          if (isWinner && rank != null) ...[
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.3),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                'Rank $rank',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
          if (isWinner) ...[
            const SizedBox(width: 4),
            const Icon(
              Icons.star,
              color: Colors.white,
              size: 16,
            ),
          ],
        ],
      ),
    );
  }
}


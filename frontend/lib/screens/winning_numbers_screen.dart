import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../models/winning_numbers.dart';
import '../models/submission.dart';
import '../config/api_config.dart';
import '../config/colors.dart';

class WinningNumbersScreen extends StatefulWidget {
  const WinningNumbersScreen({super.key});

  @override
  State<WinningNumbersScreen> createState() => _WinningNumbersScreenState();
}

class _WinningNumbersScreenState extends State<WinningNumbersScreen> {
  final ApiService _api = ApiService();
  List<WinningNumbers> _winningNumbers = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  int _currentPage = 1;
  bool _hasMore = true;
  final int _limit = 20;

  @override
  void initState() {
    super.initState();
    _loadWinningNumbers();
  }

  Future<void> _loadWinningNumbers({bool loadMore = false}) async {
    if (loadMore) {
      setState(() => _isLoadingMore = true);
    } else {
    setState(() {
        _isLoading = true;
        _currentPage = 1;
        _winningNumbers = [];
        _hasMore = true;
      });
    }

    try {
      final response = await _api.get(
        '${ApiConfig.winners}?page=$_currentPage&limit=$_limit',
      );
      
      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final List<dynamic> winnersData = data['winners'] ?? [];
        final Map<String, dynamic>? pagination = data['pagination'];

        final newWinningNumbers = winnersData
            .map((json) {
              try {
                return WinningNumbers.fromJson(json);
              } catch (e) {

                return null;
              }
            })
            .whereType<WinningNumbers>()
            .toList();

        setState(() {
          if (loadMore) {
            _winningNumbers.addAll(newWinningNumbers);
          } else {
            _winningNumbers = newWinningNumbers;
          }
          _hasMore = pagination?['hasMore'] ?? false;
          _isLoading = false;
          _isLoadingMore = false;
        });
      } else {
        setState(() {
          _isLoading = false;
          _isLoadingMore = false;
        });
      }
    } catch (e) {

      setState(() {
        _isLoading = false;
        _isLoadingMore = false;
      });
    }
  }

  Future<void> _loadMoreWinningNumbers() async {
    if (!_isLoadingMore && _hasMore) {
      setState(() => _currentPage++);
      await _loadWinningNumbers(loadMore: true);
    }
  }

  Future<void> _showMyWinningsDialog(WinningNumbers winner) async {
    // Show loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(color: AppColors.brightYellow),
      ),
    );

    try {
      // Fetch only current user's submissions for the specific date
      final response = await _api.get(
        '${ApiConfig.submissions}?start_date=${winner.date}&end_date=${winner.date}&limit=10000',
      );

      if (mounted) {
        Navigator.pop(context); // Close loading dialog
      }

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        final submissions = data
            .map((json) {
              try {
                return Submission.fromJson(json);
    } catch (e) {
                return null;
              }
            })
            .whereType<Submission>()
            .toList();

        // Match user's submissions with winning numbers
        List<Map<String, dynamic>> myWinnings = [];
        for (var winningNumber in winner.numbers) {
          final matchingSubmissions = submissions
              .where((sub) => sub.number == winningNumber.number)
              .toList();
          if (matchingSubmissions.isNotEmpty) {
            for (var submission in matchingSubmissions) {
              myWinnings.add({
                'rank': winningNumber.rank,
                'number': winningNumber.number,
                'count': submission.count,
                'amount': submission.amount,
              });
            }
          }
        }

        if (mounted) {
          showDialog(
            context: context,
            builder: (context) => _MyWinningsDialog(
              winner: winner,
              myWinnings: myWinnings,
            ),
          );
        }
      } else {
        throw Exception('Failed to load submissions');
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // Close loading dialog if still open
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.black,
      appBar: AppBar(
        backgroundColor: AppColors.darkCharcoal,
        title: const Text(
          'Daily Winning Numbers',
          style: TextStyle(color: AppColors.brightYellow),
        ),
        iconTheme: const IconThemeData(color: AppColors.brightYellow),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadWinningNumbers,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: AppColors.brightYellow,
              ),
            )
          : _winningNumbers.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.emoji_events,
                          size: 64, color: Colors.grey[700]),
                      const SizedBox(height: 16),
                      const Text(
                        'No winning numbers yet',
                        style: TextStyle(color: Colors.white, fontSize: 18),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Check back later for winning numbers',
                        style: TextStyle(color: Colors.grey[400], fontSize: 14),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadWinningNumbers,
                  color: AppColors.brightYellow,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _winningNumbers.length + (_hasMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _winningNumbers.length) {
                        // Load More button
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                            child: _isLoadingMore
                                ? const CircularProgressIndicator(
                                    color: AppColors.brightYellow,
                                  )
                                : ElevatedButton.icon(
                                    onPressed: _loadMoreWinningNumbers,
                                    icon: const Icon(Icons.arrow_downward, color: Colors.black),
                                    label: const Text(
                                      'Load More',
                                      style: TextStyle(
                                        color: Colors.black,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.brightYellow,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 32,
                                        vertical: 12,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                  ),
                          ),
                        );
                      }

                      final winner = _winningNumbers[index];
                      return _WinningNumberCard(
                        winner: winner,
                        onViewMyWinnings: _showMyWinningsDialog,
                      );
                    },
                  ),
                ),
    );
  }
}

class _WinningNumberCard extends StatelessWidget {
  final WinningNumbers winner;
  final Function(WinningNumbers) onViewMyWinnings;

  const _WinningNumberCard({
    required this.winner,
    required this.onViewMyWinnings,
  });

  String _formatDate(String dateStr) {
    try {
      final parts = dateStr.split('-');
      if (parts.length == 3) {
        return '${parts[2]}/${parts[1]}/${parts[0]}';
      }
      return dateStr;
    } catch (e) {
      return dateStr;
    }
  }

  Widget _buildNumberWidget(WinningNumber wn, {double? width, double? fontSize}) {
    return Container(
      width: width ?? 80,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.brightYellow,
            AppColors.brightYellow.withOpacity(0.7),
          ],
        ),
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: AppColors.brightYellow.withOpacity(0.3),
            blurRadius: 8,
            spreadRadius: 0,
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            '#${wn.rank}',
            style: const TextStyle(
              color: Colors.black87,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            wn.number,
            style: TextStyle(
              color: Colors.black,
              fontSize: fontSize ?? 20,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNumbersGrid() {
    final numbers = winner.numbers;
    
    if (numbers.isEmpty) {
      return const SizedBox.shrink();
    }

    // First 5 numbers in two rows
    final first5 = numbers.take(5).toList();
    final remaining = numbers.length > 5 ? numbers.skip(5).toList() : <WinningNumber>[];

    return LayoutBuilder(
      builder: (context, constraints) {
        // Calculate width for remaining numbers to fit exactly 5 per row
        final availableWidth = constraints.maxWidth;
        final spacing = 8.0;
        final smallBoxWidth = (availableWidth - (spacing * 4)) / 5; // 4 spaces between 5 boxes
        
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // First 5 numbers (shown in 2 rows with larger size)
            if (first5.isNotEmpty) ...[
              Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: first5.map((wn) => _buildNumberWidget(wn, width: 80, fontSize: 20)).toList(),
              ),
            ],
            
            // Space between first 5 and rest
            if (remaining.isNotEmpty) ...[
              const SizedBox(height: 24),
              // Remaining numbers (exactly 5 per row with smaller size)
              ...List.generate(
                (remaining.length / 5).ceil(),
                (rowIndex) {
                  final startIndex = rowIndex * 5;
                  final endIndex = (startIndex + 5).clamp(0, remaining.length);
                  final rowNumbers = remaining.sublist(startIndex, endIndex);
                  
                  return Padding(
                    padding: EdgeInsets.only(bottom: rowIndex < (remaining.length / 5).ceil() - 1 ? 8 : 0),
                    child: Row(
                      children: rowNumbers.asMap().entries.map((entry) {
                        final index = entry.key;
                        final wn = entry.value;
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildNumberWidget(wn, width: smallBoxWidth, fontSize: 16),
                            if (index < rowNumbers.length - 1) SizedBox(width: spacing),
                          ],
                        );
                      }).toList(),
                    ),
                  );
                },
              ),
            ],
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.cardBackground,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey[800]!),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.brightYellow.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.emoji_events,
                        color: AppColors.brightYellow,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _formatDate(winner.date),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        InkWell(
                          onTap: () => onViewMyWinnings(winner),
                      child: Row(
                        children: [
                              const Icon(
                                Icons.emoji_events,
                                size: 14,
                                color: AppColors.brightYellow,
                              ),
                              const SizedBox(width: 4),
                          const Text(
                                'My Winnings',
                            style: TextStyle(
                                  color: AppColors.brightYellow,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(color: Colors.grey, height: 1),
            const SizedBox(height: 16),
            // Numbers Grid
            _buildNumbersGrid(),
          ],
        ),
      ),
    );
  }
}

class _MyWinningsDialog extends StatelessWidget {
  final WinningNumbers winner;
  final List<Map<String, dynamic>> myWinnings;

  const _MyWinningsDialog({
    required this.winner,
    required this.myWinnings,
  });

  String _formatDate(String dateStr) {
    try {
      final parts = dateStr.split('-');
      if (parts.length == 3) {
        return '${parts[2]}/${parts[1]}/${parts[0]}';
      }
      return dateStr;
    } catch (e) {
      return dateStr;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 500,
        constraints: const BoxConstraints(maxHeight: 600),
        decoration: BoxDecoration(
          color: AppColors.darkCharcoal,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.5),
              blurRadius: 20,
              spreadRadius: 5,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
                border: Border(
                  bottom: BorderSide(
                    color: AppColors.brightYellow.withOpacity(0.3),
                    width: 1,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.brightYellow.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.emoji_events,
                      color: AppColors.brightYellow,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'My Winnings - ${_formatDate(winner.date)}',
                          style: const TextStyle(
                              color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          myWinnings.isEmpty
                              ? 'No winnings'
                              : '${myWinnings.length} winning number(s)',
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.grey),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            // Content
            Expanded(
              child: myWinnings.isEmpty
                  ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.info_outline, size: 64, color: Colors.grey),
                          SizedBox(height: 16),
                          Text(
                            'No winnings',
                            style: TextStyle(color: Colors.white, fontSize: 18),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'You didn\'t win on this date',
                            style: TextStyle(color: Colors.grey, fontSize: 14),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(20),
                      itemCount: myWinnings.length,
                      itemBuilder: (context, index) {
                        final winning = myWinnings[index];
                        final rank = winning['rank'] as int;
                        final number = winning['number'] as String;
                        final count = winning['count'] as int;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: AppColors.cardBackground,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey[800]!),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                // Rank Badge
                                Container(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        AppColors.brightYellow,
                                        AppColors.brightYellow.withOpacity(0.7),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                    boxShadow: [
                                      BoxShadow(
                                        color: AppColors.brightYellow.withOpacity(0.3),
                                        blurRadius: 8,
                                        spreadRadius: 0,
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                      Text(
                                        '#$rank',
                                        style: const TextStyle(
                                          color: Colors.black87,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        number,
                                        style: const TextStyle(
                                          color: Colors.black,
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 1,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 16),
                                // Details
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Winning Number',
                                        style: TextStyle(
                                          color: Colors.grey[400],
                                          fontSize: 12,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.confirmation_number,
                                            size: 16,
                                            color: AppColors.brightYellow,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Count: $count',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/api_service.dart';
import '../config/api_config.dart';
import '../models/user.dart';
import '../models/submission.dart';
import '../models/winning_numbers.dart';
import '../config/colors.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final ApiService _api = ApiService();
  List<User> _users = [];
  List<Submission> _submissions = [];
  List<WinningNumbers> _winningNumbers = [];
  bool _isLoading = true;
  bool _isLoadingWinners = false;
  bool _isLoadingMoreWinners = false;
  int _winnersPage = 1;
  bool _hasMoreWinners = true;
  final int _winnersLimit = 20;
  
  // Submissions pagination
  bool _isLoadingMoreSubmissions = false;
  int _submissionsPage = 1;
  bool _hasMoreSubmissions = true;
  final int _submissionsLimit = 50;
  final ScrollController _submissionsScrollController = ScrollController();
  
  int _selectedIndex = 0;
  late DateTime _startDate;
  late DateTime _endDate;
  String? _selectedUserId; // null means all users

  _AdminDashboardScreenState() {
    // Initialize with today's date at midnight UTC to avoid timezone issues
    final now = DateTime.now();
    final todayUtc = DateTime.utc(now.year, now.month, now.day);
    _startDate = todayUtc;
    _endDate = todayUtc;
  }

  @override
  void initState() {
    super.initState();
    _loadUsers();
    _loadSubmissions();
    _submissionsScrollController.addListener(_onSubmissionsScroll);
  }

  @override
  void dispose() {
    _submissionsScrollController.dispose();
    super.dispose();
  }

  void _onSubmissionsScroll() {
    if (_submissionsScrollController.position.pixels >=
            _submissionsScrollController.position.maxScrollExtent * 0.8 &&
        !_isLoadingMoreSubmissions &&
        _hasMoreSubmissions) {
      _loadSubmissions(loadMore: true);
    }
  }

  Future<void> _loadUsers() async {
    setState(() => _isLoading = true);
    try {

      final response = await _api.get(ApiConfig.users);



      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        // Backend returns {users: [...], pagination: {...}}
        final List<dynamic> usersList = data['users'] ?? data;


        setState(() {
          _users = usersList.map((json) => User.fromJson(json)).toList();
          _isLoading = false;
        });
      } else {

        setState(() => _isLoading = false);
      }
    } catch (e) {

      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadSubmissions({bool loadMore = false}) async {
    if (loadMore) {
      if (_isLoadingMoreSubmissions || !_hasMoreSubmissions) return;
      setState(() => _isLoadingMoreSubmissions = true);
    } else {
      setState(() {
        _isLoading = true;
        _submissionsPage = 1;
        _submissions = [];
        _hasMoreSubmissions = true;
      });
    }

    try {
      String url = ApiConfig.submissions;
      List<String> queryParams = [];

      // Add user filter if selected
      if (_selectedUserId != null) {
        queryParams.add('user_id=$_selectedUserId');
      }

      // Add date range filter
      final startDateStr = _startDate.toIso8601String().split('T')[0];
      final endDateStr = _endDate.toIso8601String().split('T')[0];
      queryParams.add('start_date=$startDateStr');
      queryParams.add('end_date=$endDateStr');
      
      // Add pagination
      queryParams.add('page=$_submissionsPage');
      queryParams.add('limit=$_submissionsLimit');

      if (queryParams.isNotEmpty) {
        url = '$url?${queryParams.join('&')}';
      }

      final response = await _api.get(url);

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);

        List<Submission> newSubmissions = data
            .map((json) {
              try {
                return Submission.fromJson(json);
              } catch (e) {
                return null;
              }
            })
            .whereType<Submission>()
            .toList();

        setState(() {
          if (loadMore) {
            _submissions.addAll(newSubmissions);
            _isLoadingMoreSubmissions = false;
          } else {
            _submissions = newSubmissions;
            _isLoading = false;
          }
          
          // Check if there are more submissions to load
          _hasMoreSubmissions = newSubmissions.length >= _submissionsLimit;
          
          if (newSubmissions.isNotEmpty) {
            _submissionsPage++;
          }
        });
      } else {
        setState(() {
          if (loadMore) {
            _isLoadingMoreSubmissions = false;
          } else {
            _isLoading = false;
          }
        });
      }
    } catch (e) {
      setState(() {
        if (loadMore) {
          _isLoadingMoreSubmissions = false;
        } else {
          _isLoading = false;
        }
      });
    }
  }

  Future<void> _loadWinningNumbers({bool loadMore = false}) async {
    if (loadMore) {
      setState(() => _isLoadingMoreWinners = true);
    } else {
      setState(() {
        _isLoadingWinners = true;
        _winnersPage = 1;
        _winningNumbers = [];
        _hasMoreWinners = true;
      });
    }

    try {
      final response = await _api.get(
        '${ApiConfig.winners}?page=$_winnersPage&limit=$_winnersLimit',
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
          _hasMoreWinners = pagination?['hasMore'] ?? false;
          _isLoadingWinners = false;
          _isLoadingMoreWinners = false;
        });

      } else {

        setState(() {
          _isLoadingWinners = false;
          _isLoadingMoreWinners = false;
        });
      }
    } catch (e) {

      setState(() {
        _isLoadingWinners = false;
        _isLoadingMoreWinners = false;
      });
    }
  }

  Future<void> _loadMoreWinningNumbers() async {
    if (!_isLoadingMoreWinners && _hasMoreWinners) {
      setState(() => _winnersPage++);
      await _loadWinningNumbers(loadMore: true);
    }
  }

  Future<void> _selectStartDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _startDate.toLocal(),
      firstDate: DateTime(2020),
      lastDate: _endDate.toLocal(),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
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
      if (selectedUtcDate != _startDate) {
        setState(() {
          _startDate = selectedUtcDate;
        });
        _loadSubmissions();
      }
    }
  }

  Future<void> _selectEndDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _endDate.toLocal(),
      firstDate: _startDate.toLocal(),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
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
      if (selectedUtcDate != _endDate) {
        setState(() {
          _endDate = selectedUtcDate;
        });
        _loadSubmissions();
      }
    }
  }

  String _getFormattedDate(DateTime date) {
    // Use UTC date components directly to avoid timezone shifting
    return '${date.day}/${date.month}/${date.year}';
  }

  Future<void> _showNumberDistribution() async {
    // Show loading dialog first
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(color: AppColors.brightYellow),
      ),
    );

    try {
      // Fetch today's submissions directly from API (ignore current filters)
      final now = DateTime.now();
      final todayDate = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      

      
      String url = '${ApiConfig.submissions}?start_date=$todayDate&end_date=$todayDate&limit=5000';
      
      final response = await _api.get(url);
      
      if (mounted) {
        Navigator.pop(context); // Close loading dialog
      }

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        final todaysSubmissions = data
            .map((json) {
              try {
                return Submission.fromJson(json);
              } catch (e) {

                return null;
              }
            })
            .whereType<Submission>()
            .toList();



        // Calculate number distribution from today's submissions
        Map<String, int> distribution = {};
        for (var submission in todaysSubmissions) {
          distribution[submission.number] =
              (distribution[submission.number] ?? 0) + submission.count;
        }

        // Convert to list and sort by count (descending)
        var sortedList = distribution.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));

        if (mounted) {
          showDialog(
            context: context,
            builder: (context) => Dialog(
        backgroundColor: AppColors.cardBackground,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 500, maxHeight: 600),
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Today\'s Number Distribution',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _getFormattedDate(DateTime.now().toUtc()),
                        style: TextStyle(
                          color: Colors.grey[400],
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(color: Colors.grey),
              const SizedBox(height: 12),
              if (sortedList.isEmpty)
                const Expanded(
                  child: Center(
                    child: Text(
                      'No submissions found',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: sortedList.length,
                    itemBuilder: (context, index) {
                      final entry = sortedList[index];
                      final number = entry.key;
                      final count = entry.value;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.grey[900],
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color: AppColors.brightYellow.withOpacity(0.3)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color:
                                        AppColors.brightYellow.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Center(
                                    child: Text(
                                      '${index + 1}',
                                      style: const TextStyle(
                                        color: AppColors.brightYellow,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  number,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 2,
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppColors.brightYellow,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.confirmation_number,
                                      size: 16, color: Colors.black),
                                  const SizedBox(width: 4),
                                  Text(
                                    '$count',
                                    style: const TextStyle(
                                      color: Colors.black,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.brightYellow.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: AppColors.brightYellow.withOpacity(0.3)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total Submissions:',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${sortedList.fold<int>(0, (sum, entry) => sum + entry.value)}',
                      style: const TextStyle(
                        color: AppColors.brightYellow,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
            ),
          );
        }
      } else {

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to load today\'s submissions'),
              backgroundColor: Colors.red,
            ),
          );
        }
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

  Future<void> _createUser() async {
    final result = await showDialog(
      context: context,
      builder: (context) => const CreateUserDialog(),
    );

    if (result == true) {
      _loadUsers();
    }
  }

  Future<void> _toggleUserStatus(User user) async {
    final newStatus = user.status == 'active' ? 'suspended' : 'active';
    final action = newStatus == 'suspended' ? 'Block' : 'Unblock';
    
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: Text(
          '$action User',
          style: const TextStyle(color: Colors.white),
        ),
        content: Text(
          'Are you sure you want to $action ${user.name}?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: newStatus == 'suspended' ? Colors.red : Colors.green,
            ),
            child: Text(action, style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final response = await _api.put(
        '${ApiConfig.users}/${user.id}',
        {'status': newStatus},
      );

      if (response.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('User ${newStatus == 'suspended' ? 'blocked' : 'unblocked'} successfully'),
              backgroundColor: Colors.green,
            ),
          );
          _loadUsers();
        }
      } else {
        throw Exception('Failed to update user status');
      }
    } catch (e) {
      if (mounted) {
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
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await AuthService().logout();
              if (mounted) {
                Navigator.pushReplacementNamed(context, '/calculator');
              }
            },
          ),
        ],
      ),
      body: _selectedIndex == 0
          ? _buildSubmissionsTab()
          : _selectedIndex == 1
              ? _buildWinningNumbersTab()
              : _selectedIndex == 2
                  ? _buildUsersTab()
                  : _buildStatsTab(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
          if (index == 1 && _winningNumbers.isEmpty) {
            _loadWinningNumbers();
          }
        },
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.list_alt), label: 'Submissions'),
          NavigationDestination(icon: Icon(Icons.emoji_events), label: 'Winners'),
          NavigationDestination(icon: Icon(Icons.people), label: 'Users'),
          NavigationDestination(icon: Icon(Icons.analytics), label: 'Stats'),
        ],
      ),
      floatingActionButton: _selectedIndex == 2
          ? FloatingActionButton.extended(
              onPressed: _createUser,
              icon: const Icon(Icons.add),
              label: const Text('Create User'),
              backgroundColor: AppColors.black,
            )
          : null,
    );
  }

  Widget _buildUsersTab() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.black, AppColors.darkCharcoal],
            ),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10),
            ],
          ),
          child: SafeArea(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: AppColors.brightYellow.withOpacity(0.2),
                  child: const Icon(Icons.person,
                      size: 30, color: AppColors.brightYellow),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Welcome, ${AuthService().currentUser?.name ?? "Admin"}',
                        style: const TextStyle(
                            color: AppColors.brightYellow,
                            fontSize: 20,
                            fontWeight: FontWeight.bold),
                      ),
                      const Text(
                        'Managing Users',
                        style: TextStyle(
                            color: AppColors.brightYellow,
                            fontSize: 14,
                            fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: _users.isEmpty
              ? const Center(child: Text('No users found'))
              : ListView.builder(
                  itemCount: _users.length,
                  padding: const EdgeInsets.all(16),
                  itemBuilder: (context, index) {
                    return _UserCard(
                        user: _users[index], 
                        onToggleStatus: () => _toggleUserStatus(_users[index]));
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildSubmissionsTab() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.black, AppColors.darkCharcoal],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Submissions',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold),
                          ),
                          Text(
                            'Total: ${_submissions.fold<int>(0, (sum, submission) => sum + submission.count)} submissions (${_submissions.length} entries)',
                            style: TextStyle(
                                color: Colors.grey[400], fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.bar_chart,
                          color: AppColors.brightYellow),
                      onPressed: _showNumberDistribution,
                      tooltip: 'View number distribution',
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh, color: Colors.white),
                      onPressed: _loadSubmissions,
                      tooltip: 'Refresh submissions',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Date Range and User filters
                Row(
                  children: [
                    // Start Date
                    Expanded(
                      flex: 2,
                      child: InkWell(
                        onTap: () => _selectStartDate(context),
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: Colors.grey[900],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey[700]!),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.calendar_today,
                                  size: 16, color: AppColors.brightYellow),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _getFormattedDate(_startDate),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(Icons.arrow_forward, size: 16, color: Colors.grey),
                    ),
                    // End Date
                    Expanded(
                      flex: 2,
                      child: InkWell(
                        onTap: () => _selectEndDate(context),
                        child: Container(
                          height: 48,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: Colors.grey[900],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey[700]!),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.calendar_today,
                                  size: 16, color: AppColors.brightYellow),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _getFormattedDate(_endDate),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // User Filter - Icon Only
                    PopupMenuButton<String?>(
                      icon: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: _selectedUserId != null 
                              ? AppColors.brightYellow.withOpacity(0.2)
                              : Colors.grey[900],
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _selectedUserId != null 
                                ? AppColors.brightYellow
                                : Colors.grey[700]!,
                          ),
                        ),
                        child: const Icon(
                          Icons.person,
                          color: AppColors.brightYellow,
                          size: 20,
                        ),
                      ),
                      color: AppColors.cardBackground,
                      offset: const Offset(0, 52),
                      onSelected: (String? value) {
                        setState(() {
                          _selectedUserId = value;
                        });
                        _loadSubmissions();
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem<String?>(
                          value: null,
                          child: Text('All Users', style: TextStyle(color: Colors.white)),
                        ),
                        ..._users.map((user) {
                          return PopupMenuItem<String?>(
                            value: user.id,
                            child: Text(
                              '${user.name}${user.mobile != null ? ' (${user.mobile})' : ''}',
                              style: const TextStyle(color: Colors.white, fontSize: 14),
                            ),
                          );
                        }).toList(),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: _submissions.isEmpty
              ? Center(
                  child: Text(
                    'No submissions for ${_getFormattedDate(_startDate)} - ${_getFormattedDate(_endDate)}',
                    style: const TextStyle(color: Colors.white70),
                  ),
                )
              : ListView.builder(
                  controller: _submissionsScrollController,
                  itemCount: _submissions.length + (_isLoadingMoreSubmissions ? 1 : 0),
                  padding: const EdgeInsets.all(16),
                  itemBuilder: (context, index) {
                    if (index == _submissions.length) {
                      // Loading indicator at the bottom
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.brightYellow,
                          ),
                        ),
                      );
                    }
                    return _SubmissionCard(submission: _submissions[index]);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildWinningNumbersTab() {
    return Column(
      children: [
        Container(
          color: AppColors.cardBackground,
          padding: const EdgeInsets.all(16),
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Winning Numbers',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_winningNumbers.length} record(s)',
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _showAddWinningNumbersDialog(),
                      icon: const Icon(Icons.add, color: Colors.black),
                      label: const Text(
                        'Add Winners',
                        style: TextStyle(color: Colors.black, fontSize: 16),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.brightYellow,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: _isLoadingWinners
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
                            'Add your first winning numbers to get started',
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
                        itemCount: _winningNumbers.length + (_hasMoreWinners ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == _winningNumbers.length) {
                            // Load More button
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              child: Center(
                                child: _isLoadingMoreWinners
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
                            onEdit: () => _editWinningNumbers(winner),
                            onDelete: () => _deleteWinningNumbers(winner),
                            onViewWinners: _showWinnersListDialog,
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }

  void _showAddWinningNumbersDialog() async {
    final result = await showDialog(
      context: context,
      builder: (context) => const AddWinningNumbersDialog(),
    );
    
    if (result == true) {
      _loadWinningNumbers();
    }
  }

  void _editWinningNumbers(WinningNumbers winner) async {
    final result = await showDialog(
      context: context,
      builder: (context) => EditWinningNumbersDialog(winner: winner),
    );
    
    if (result == true) {
      _loadWinningNumbers();
    }
  }

  Future<void> _deleteWinningNumbers(WinningNumbers winner) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: const Text('Delete Winning Numbers', style: TextStyle(color: Colors.white)),
        content: Text(
          'Are you sure you want to delete winning numbers for ${winner.date}?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final response = await _api.delete('${ApiConfig.winners}/${winner.id}');

      if (response.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Winning numbers deleted successfully'),
              backgroundColor: Colors.green,
            ),
          );
          _loadWinningNumbers();
        }
      } else {
        throw Exception('Failed to delete winning numbers');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _showWinnersListDialog(WinningNumbers winner) async {
    // Show loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(color: AppColors.brightYellow),
      ),
    );

    try {
      // Fetch submissions for the specific date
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

        // Match submissions with winning numbers
        Map<String, List<Submission>> winnersByNumber = {};
        for (var winningNumber in winner.numbers) {
          final matchingSubmissions = submissions
              .where((sub) => sub.number == winningNumber.number)
              .toList();
          if (matchingSubmissions.isNotEmpty) {
            winnersByNumber[winningNumber.number] = matchingSubmissions;
          }
        }

        if (mounted) {
          showDialog(
            context: context,
            builder: (context) => WinnersListDialog(
              winner: winner,
              winnersByNumber: winnersByNumber,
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

  Widget _buildStatsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _StatCard(
          title: 'Total Users',
          value: _users.length.toString(),
          icon: Icons.people,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: 16),
        _StatCard(
          title: 'Active Users',
          value: _users.where((u) => u.status == 'active').length.toString(),
          icon: Icons.check_circle,
          color: Colors.green,
        ),
        const SizedBox(height: 16),
        _StatCard(
          title: 'Suspended Users',
          value: _users.where((u) => u.status == 'suspended').length.toString(),
          icon: Icons.block,
          color: Colors.red,
        ),
        const SizedBox(height: 16),
        _StatCard(
          title: 'Today\'s Submissions',
          value: _submissions
              .fold<int>(0, (sum, submission) => sum + submission.count)
              .toString(),
          icon: Icons.list_alt,
          color: Colors.blue,
        ),
      ],
    );
  }
}

class _SubmissionCard extends StatelessWidget {
  final Submission submission;

  const _SubmissionCard({required this.submission});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: AppColors.cardBackground,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: AppColors.brightYellow.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(
                  submission.number,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.brightYellow,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (submission.userName != null) ...[
                    Row(
                      children: [
                        const Icon(Icons.person,
                            size: 14, color: AppColors.brightYellow),
                        const SizedBox(width: 4),
                        Text(
                          submission.userName!,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                  ],
                  if (submission.userMobile != null) ...[
                    Row(
                      children: [
                        const Icon(Icons.phone,
                            size: 14, color: AppColors.amberYellow),
                        const SizedBox(width: 4),
                        Text(
                          submission.userMobile!,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey[300],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                  ],
                  const SizedBox(height: 4),
                  Row(
                    children: [
                        if (submission.count > 1) ...[
                        _Badge(
                          text: '×${submission.count}',
                          color: AppColors.brightYellow,
                        ),
                        const SizedBox(width: 8),
                      ],
                        const SizedBox(height: 4),
                      Text(
                        '₹${submission.amount}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.brightYellow,
                        ),
                      ),
                                            const SizedBox(width: 8),

                      // _Badge(
                      //   text: submission.status,
                      //   color: submission.status == 'paid'
                      //       ? Colors.green
                      //       : Colors.orange,
                      // ),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _formatTime(submission.createdAt),
                  style: TextStyle(color: Colors.grey[400], fontSize: 12),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else {
      return '${date.hour}:${date.minute.toString().padLeft(2, '0')}';
    }
  }
}

class _UserCard extends StatelessWidget {
  final User user;
  final VoidCallback onToggleStatus;

  const _UserCard({required this.user, required this.onToggleStatus});

  @override
  Widget build(BuildContext context) {
    final isActive = user.status == 'active';
    
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      color: AppColors.cardBackground,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            // CircleAvatar(
            //   radius: 30,
            //   backgroundColor:
            //       Theme.of(context).colorScheme.primary.withOpacity(0.1),
            //   child: Text(
            //     user.name[0].toUpperCase(),
            //     style: TextStyle(
            //       color: Theme.of(context).colorScheme.primary,
            //       fontSize: 20,
            //       fontWeight: FontWeight.bold,
            //     ),
            //   ),
            // ),
            // const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user.name,
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      _Badge(text: user.role, color: Colors.blue),
                      const SizedBox(width: 8),
                      _Badge(
                        text: user.status,
                        color:
                            user.status == 'active' ? Colors.green : Colors.red,
                      ),
                      if (user.unlockNumber != null) ...[
                        const SizedBox(width: 8),
                        _Badge(
                            text: 'Key: ${user.unlockNumber}',
                            color: Colors.purple),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(
                isActive ? Icons.block : Icons.check_circle,
                color: isActive ? Colors.red : Colors.green,
              ),
              onPressed: () => onToggleStatus(),
              tooltip: isActive ? 'Block User' : 'Unblock User',
            ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;
  final Color color;

  const _Badge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        text,
        style:
            TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard(
      {required this.title,
      required this.value,
      required this.icon,
      required this.color});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      color: AppColors.cardBackground,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: color == Colors.green
                    ? Colors.green.withOpacity(0.2)
                    : color == Colors.red
                        ? Colors.red.withOpacity(0.2)
                        : AppColors.brightYellow.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 32),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(color: Colors.grey[400], fontSize: 14)),
                  const SizedBox(height: 4),
                  Text(value,
                      style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CreateUserDialog extends StatefulWidget {
  const CreateUserDialog({super.key});

  @override
  State<CreateUserDialog> createState() => _CreateUserDialogState();
}

class _CreateUserDialogState extends State<CreateUserDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _mobileController = TextEditingController();
  final _passwordController = TextEditingController();
  final _unlockNumberController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    _passwordController.dispose();
    _unlockNumberController.dispose();
    super.dispose();
  }

  Future<void> _createUser() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      final ApiService _api = ApiService();
      final response = await _api.post(ApiConfig.users, {
        'name': _nameController.text,
        'mobile':
            _mobileController.text.isNotEmpty ? _mobileController.text : null,
        'password': _passwordController.text,
        'role': 'user',
        'unlock_number': _unlockNumberController.text.isNotEmpty
            ? int.tryParse(_unlockNumberController.text)
            : null,
      });

      if (response.statusCode == 201) {
        if (mounted) {
          Navigator.pop(context, true);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('User created successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        // Parse error response
        String errorMessage = 'Failed to create user';
        try {
          final errorData = jsonDecode(response.body);
          errorMessage = errorData['error'] ?? errorMessage;
        } catch (_) {}

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errorMessage),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.cardBackground,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(
        children: [
          Icon(Icons.person_add, color: AppColors.brightYellow),
          SizedBox(width: 8),
          Text(
            'Create New User',
            style: TextStyle(color: Colors.white),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                    labelText: 'Name', prefixIcon: Icon(Icons.person)),
                validator: (value) =>
                    value?.isEmpty ?? true ? 'Required' : null,
              ),
              TextFormField(
                controller: _mobileController,
                decoration: const InputDecoration(
                  labelText: 'Mobile Number',
                  prefixIcon: Icon(Icons.phone),
                  hintText: '10-digit mobile number',
                ),
                keyboardType: TextInputType.phone,
                validator: (value) {
                  if (value != null && value.isNotEmpty && value.length != 10) {
                    return 'Mobile must be 10 digits';
                  }
                  return null;
                },
              ),
              TextFormField(
                controller: _passwordController,
                decoration: const InputDecoration(
                    labelText: 'Password', prefixIcon: Icon(Icons.lock)),
                obscureText: true,
                validator: (value) =>
                    value?.isEmpty ?? true ? 'Required' : null,
              ),
              TextFormField(
                controller: _unlockNumberController,
                decoration: const InputDecoration(
                  labelText: 'Login Key (Calculator)',
                  prefixIcon: Icon(Icons.vpn_key),
                  helperText: 'e.g., 444, 777, 123',
                ),
                keyboardType: TextInputType.number,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(
            'Cancel',
            style: TextStyle(color: Colors.white70),
          ),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _createUser,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.brightYellow,
          ),
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text(
                  'Create',
                  style: TextStyle(color: Colors.black),
                ),
        ),
      ],
    );
  }
}

class AddWinningNumbersDialog extends StatefulWidget {
  const AddWinningNumbersDialog({super.key});

  @override
  State<AddWinningNumbersDialog> createState() => _AddWinningNumbersDialogState();
}

class _AddWinningNumbersDialogState extends State<AddWinningNumbersDialog> {
  final _formKey = GlobalKey<FormState>();
  final ApiService _api = ApiService();
  DateTime _selectedDate = DateTime.now();
  List<TextEditingController> _numberControllers = [TextEditingController()];
  bool _isLoading = false;

  @override
  void dispose() {
    for (var controller in _numberControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _addNumberField() {
    setState(() {
      _numberControllers.add(TextEditingController());
    });
  }

  void _removeNumberField(int index) {
    if (_numberControllers.length > 1) {
      setState(() {
        _numberControllers[index].dispose();
        _numberControllers.removeAt(index);
      });
    }
  }

  void _showPasteDialog() {
    final pasteController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: const Text(
          'Paste Numbers',
          style: TextStyle(color: Colors.white),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Paste your numbers in any format:',
              style: TextStyle(color: Colors.grey, fontSize: 14),
            ),
            const SizedBox(height: 8),
            const Text(
              '• Ranked: "1 : 867"\n• Space-separated: "014 045 046"\n• One per line',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: pasteController,
              decoration: InputDecoration(
                hintText: 'Paste numbers here...',
                hintStyle: TextStyle(color: Colors.grey[600]),
                filled: true,
                fillColor: Colors.grey[900],
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
              ),
              style: const TextStyle(color: Colors.white),
              maxLines: 10,
              minLines: 5,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              _parsePastedNumbers(pasteController.text);
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.brightYellow,
            ),
            child: const Text(
              'Import',
              style: TextStyle(color: Colors.black),
            ),
          ),
        ],
      ),
    );
  }

  void _parsePastedNumbers(String text) {
    if (text.trim().isEmpty) return;

    List<String> numbers = [];
    
    // Split by lines and spaces
    final lines = text.split('\n');
    
    for (var line in lines) {
      // Remove rank prefix (e.g., "1 : 867" -> "867")
      line = line.replaceAll(RegExp(r'^\d+\s*:\s*'), '');
      
      // Split by spaces and filter valid 3-digit numbers
      final lineNumbers = line.split(RegExp(r'\s+'))
          .where((s) => s.isNotEmpty)
          .where((s) => RegExp(r'^\d{3}$').hasMatch(s))
          .toList();
      
      numbers.addAll(lineNumbers);
    }

    if (numbers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No valid 3-digit numbers found'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Clear existing controllers
    for (var controller in _numberControllers) {
      controller.dispose();
    }

    // Create new controllers with parsed numbers
    setState(() {
      _numberControllers = numbers.map((num) {
        final controller = TextEditingController(text: num);
        return controller;
      }).toList();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${numbers.length} numbers imported successfully'),
        backgroundColor: Colors.green,
      ),
    );
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 30)),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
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
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _submitWinningNumbers() async {
    if (!_formKey.currentState!.validate()) return;

    final numbers = _numberControllers
        .map((c) => c.text.trim())
        .where((text) => text.isNotEmpty)
        .toList();

    if (numbers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter at least one winning number'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await _api.post(ApiConfig.winners, {
        'date': _selectedDate.toIso8601String().split('T')[0],
        'numbers': numbers,
      });

      if (response.statusCode == 201) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Winning numbers added successfully'),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context, true);
        }
      } else {
        final error = jsonDecode(response.body)['error'] ?? 'Failed to add winning numbers';
        throw Exception(error);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 600,
        constraints: const BoxConstraints(maxHeight: 700),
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
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Add Winning Numbers',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Enter the winning numbers for the selected date',
                          style: TextStyle(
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
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Date Section
                      const Text(
                        'Select Date',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: _selectDate,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          decoration: BoxDecoration(
                            color: Colors.grey[900],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.brightYellow.withOpacity(0.5),
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: AppColors.brightYellow.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.calendar_today,
                                  color: AppColors.brightYellow,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                '${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const Spacer(),
                              const Icon(
                                Icons.arrow_drop_down,
                                color: AppColors.brightYellow,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Numbers Section Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Row(
                          //   children: [
                          //     const Text(
                          //       'Winning Numbers',
                          //       style: TextStyle(
                          //         color: Colors.white70,
                          //         fontSize: 14,
                          //         fontWeight: FontWeight.w600,
                          //         letterSpacing: 0.5,
                          //       ),
                          //     ),
                          //     const SizedBox(width: 8),
                          //     Container(
                          //       padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          //       decoration: BoxDecoration(
                          //         color: AppColors.brightYellow.withOpacity(0.2),
                          //         borderRadius: BorderRadius.circular(12),
                          //       ),
                          //       child: Text(
                          //         '${_numberControllers.where((c) => c.text.trim().isNotEmpty).length}',
                          //         style: const TextStyle(
                          //           color: AppColors.brightYellow,
                          //           fontSize: 12,
                          //           fontWeight: FontWeight.bold,
                          //         ),
                          //       ),
                          //     ),
                          //   ],
                          // ),
                          Row(
                            children: [
                              OutlinedButton.icon(
                                onPressed: _showPasteDialog,
                                icon: const Icon(Icons.content_paste, size: 16, color: AppColors.brightYellow),
                                label: const Text(
                                  'Paste',
                                  style: TextStyle(color: AppColors.brightYellow, fontSize: 13),
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: AppColors.brightYellow),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton.icon(
                                onPressed: _addNumberField,
                                icon: const Icon(Icons.add, size: 18, color: Colors.black),
                                label: const Text(
                                  'Add',
                                  style: TextStyle(color: Colors.black, fontSize: 13),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.brightYellow,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Numbers List
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.grey[900],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.grey[800]!,
                            ),
                          ),
                          child: _numberControllers.isEmpty
                              ? const Center(
                                  child: Text(
                                    'No numbers added yet',
                                    style: TextStyle(color: Colors.grey),
                                  ),
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.all(12),
                                  itemCount: _numberControllers.length,
                                  separatorBuilder: (context, index) => const SizedBox(height: 8),
                                  itemBuilder: (context, index) {
                                    return Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                      decoration: BoxDecoration(
                                        color: AppColors.cardBackground,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: Colors.grey[800]!,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 36,
                                            height: 36,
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
                                            child: Center(
                                              child: Text(
                                                '${index + 1}',
                                                style: const TextStyle(
                                                  color: Colors.black,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 14,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: TextFormField(
                                              controller: _numberControllers[index],
                                              decoration: InputDecoration(
                                                hintText: 'e.g. 123',
                                                hintStyle: TextStyle(color: Colors.grey[600]),
                                                prefixIcon: const Icon(Icons.dialpad, size: 20),
                                                filled: true,
                                                fillColor: Colors.grey[850],
                                                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                                                border: OutlineInputBorder(
                                                  borderRadius: BorderRadius.circular(8),
                                                  borderSide: BorderSide.none,
                                                ),
                                                enabledBorder: OutlineInputBorder(
                                                  borderRadius: BorderRadius.circular(8),
                                                  borderSide: BorderSide.none,
                                                ),
                                                focusedBorder: OutlineInputBorder(
                                                  borderRadius: BorderRadius.circular(8),
                                                  borderSide: const BorderSide(
                                                    color: AppColors.brightYellow,
                                                    width: 2,
                                                  ),
                                                ),
                                                errorBorder: OutlineInputBorder(
                                                  borderRadius: BorderRadius.circular(8),
                                                  borderSide: const BorderSide(
                                                    color: Colors.red,
                                                    width: 1,
                                                  ),
                                                ),
                                              ),
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 16,
                                                fontWeight: FontWeight.w600,
                                                letterSpacing: 2,
                                              ),
                                              keyboardType: TextInputType.number,
                                              maxLength: 3,
                                              textAlign: TextAlign.center,
                                              buildCounter: (context, {required currentLength, required isFocused, maxLength}) => null,
                                              validator: (value) {
                                                if (value == null || value.isEmpty) return null;
                                                if (value.length != 3 || !RegExp(r'^\d{3}$').hasMatch(value)) {
                                                  return 'Must be 3 digits';
                                                }
                                                return null;
                                              },
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          if (_numberControllers.length > 1)
                                            IconButton(
                                              icon: const Icon(Icons.delete_outline, color: Colors.red, size: 22),
                                              onPressed: () => _removeNumberField(index),
                                              tooltip: 'Remove',
                                            )
                                          else
                                            const SizedBox(width: 48),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Footer Actions
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(20),
                ),
                border: Border(
                  top: BorderSide(
                    color: Colors.grey[800]!,
                    width: 1,
                  ),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isLoading ? null : () => Navigator.pop(context),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    ),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: _isLoading ? null : _submitWinningNumbers,
                    icon: _isLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.black,
                            ),
                          )
                        : const Icon(Icons.check, color: Colors.black, size: 20),
                    label: Text(
                      _isLoading ? 'Adding...' : 'Add Winners',
                      style: const TextStyle(
                        color: Colors.black,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.brightYellow,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      elevation: 2,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EditWinningNumbersDialog extends StatefulWidget {
  final WinningNumbers winner;

  const EditWinningNumbersDialog({super.key, required this.winner});

  @override
  State<EditWinningNumbersDialog> createState() => _EditWinningNumbersDialogState();
}

class _EditWinningNumbersDialogState extends State<EditWinningNumbersDialog> {
  final _formKey = GlobalKey<FormState>();
  final ApiService _api = ApiService();
  List<TextEditingController> _numberControllers = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // Pre-populate with existing numbers
    _numberControllers = widget.winner.numbers.map((wn) {
      return TextEditingController(text: wn.number);
    }).toList();
  }

  @override
  void dispose() {
    for (var controller in _numberControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _addNumberField() {
    setState(() {
      _numberControllers.add(TextEditingController());
    });
  }

  void _removeNumberField(int index) {
    if (_numberControllers.length > 1) {
      setState(() {
        _numberControllers[index].dispose();
        _numberControllers.removeAt(index);
      });
    }
  }

  void _showPasteDialog() {
    final pasteController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: const Text(
          'Paste Numbers',
          style: TextStyle(color: Colors.white),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Paste your numbers in any format:',
              style: TextStyle(color: Colors.grey, fontSize: 14),
            ),
            const SizedBox(height: 8),
            const Text(
              '• Ranked: "1 : 867"\n• Space-separated: "014 045 046"\n• One per line',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: pasteController,
              decoration: InputDecoration(
                hintText: 'Paste numbers here...',
                hintStyle: TextStyle(color: Colors.grey[600]),
                filled: true,
                fillColor: Colors.grey[900],
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
              ),
              style: const TextStyle(color: Colors.white),
              maxLines: 10,
              minLines: 5,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              _parsePastedNumbers(pasteController.text);
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.brightYellow,
            ),
            child: const Text(
              'Import',
              style: TextStyle(color: Colors.black),
            ),
          ),
        ],
      ),
    );
  }

  void _parsePastedNumbers(String text) {
    if (text.trim().isEmpty) return;

    List<String> numbers = [];
    
    final lines = text.split('\n');
    
    for (var line in lines) {
      line = line.replaceAll(RegExp(r'^\d+\s*:\s*'), '');
      
      final lineNumbers = line.split(RegExp(r'\s+'))
          .where((s) => s.isNotEmpty)
          .where((s) => RegExp(r'^\d{3}$').hasMatch(s))
          .toList();
      
      numbers.addAll(lineNumbers);
    }

    if (numbers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No valid 3-digit numbers found'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    for (var controller in _numberControllers) {
      controller.dispose();
    }

    setState(() {
      _numberControllers = numbers.map((num) {
        final controller = TextEditingController(text: num);
        return controller;
      }).toList();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${numbers.length} numbers imported successfully'),
        backgroundColor: Colors.green,
      ),
    );
  }

  Future<void> _submitWinningNumbers() async {
    if (!_formKey.currentState!.validate()) return;

    final numbers = _numberControllers
        .map((c) => c.text.trim())
        .where((text) => text.isNotEmpty)
        .toList();

    if (numbers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter at least one winning number'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await _api.put('${ApiConfig.winners}/${widget.winner.id}', {
        'numbers': numbers,
      });

      if (response.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Winning numbers updated successfully'),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context, true);
        }
      } else {
        final error = jsonDecode(response.body)['error'] ?? 'Failed to update winning numbers';
        throw Exception(error);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 600,
        constraints: const BoxConstraints(maxHeight: 700),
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
            // Same UI as AddWinningNumbersDialog but with "Edit" in title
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
                      Icons.edit,
                      color: AppColors.brightYellow,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Edit Winning Numbers',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Update the winning numbers',
                          style: TextStyle(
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
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Date display (read-only)
                      const Text(
                        'Date',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          color: Colors.grey[800],
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.grey[700]!,
                            width: 1.5,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.grey[700],
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.calendar_today,
                                color: Colors.grey,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              widget.winner.date,
                              style: const TextStyle(
                                color: Colors.grey,
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Numbers Section Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Row(
                          //   children: [
                          //     const Text(
                          //       'Winning Numbers',
                          //       style: TextStyle(
                          //         color: Colors.white70,
                          //         fontSize: 14,
                          //         fontWeight: FontWeight.w600,
                          //         letterSpacing: 0.5,
                          //       ),
                          //     ),
                          //     const SizedBox(width: 8),
                          //     Container(
                          //       padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          //       decoration: BoxDecoration(
                          //         color: AppColors.brightYellow.withOpacity(0.2),
                          //         borderRadius: BorderRadius.circular(12),
                          //       ),
                          //       child: Text(
                          //         '${_numberControllers.where((c) => c.text.trim().isNotEmpty).length}',
                          //         style: const TextStyle(
                          //           color: AppColors.brightYellow,
                          //           fontSize: 12,
                          //           fontWeight: FontWeight.bold,
                          //         ),
                          //       ),
                          //     ),
                          //   ],
                          // ),
                          Row(
                            children: [
                              OutlinedButton.icon(
                                onPressed: _showPasteDialog,
                                icon: const Icon(Icons.content_paste, size: 16, color: AppColors.brightYellow),
                                label: const Text(
                                  'Paste',
                                  style: TextStyle(color: AppColors.brightYellow, fontSize: 13),
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: AppColors.brightYellow),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton.icon(
                                onPressed: _addNumberField,
                                icon: const Icon(Icons.add, size: 18, color: Colors.black),
                                label: const Text(
                                  'Add',
                                  style: TextStyle(color: Colors.black, fontSize: 13),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.brightYellow,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Numbers List
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.grey[900],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.grey[800]!,
                            ),
                          ),
                          child: _numberControllers.isEmpty
                              ? const Center(
                                  child: Text(
                                    'No numbers added yet',
                                    style: TextStyle(color: Colors.grey),
                                  ),
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.all(12),
                                  itemCount: _numberControllers.length,
                                  separatorBuilder: (context, index) => const SizedBox(height: 8),
                                  itemBuilder: (context, index) {
                                    return Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                      decoration: BoxDecoration(
                                        color: AppColors.cardBackground,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: Colors.grey[800]!,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 36,
                                            height: 36,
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
                                            child: Center(
                                              child: Text(
                                                '${index + 1}',
                                                style: const TextStyle(
                                                  color: Colors.black,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 14,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: TextFormField(
                                              controller: _numberControllers[index],
                                              decoration: InputDecoration(
                                                hintText: 'e.g. 123',
                                                hintStyle: TextStyle(color: Colors.grey[600]),
                                                prefixIcon: const Icon(Icons.dialpad, size: 20),
                                                filled: true,
                                                fillColor: Colors.grey[850],
                                                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                                                border: OutlineInputBorder(
                                                  borderRadius: BorderRadius.circular(8),
                                                  borderSide: BorderSide.none,
                                                ),
                                                enabledBorder: OutlineInputBorder(
                                                  borderRadius: BorderRadius.circular(8),
                                                  borderSide: BorderSide.none,
                                                ),
                                                focusedBorder: OutlineInputBorder(
                                                  borderRadius: BorderRadius.circular(8),
                                                  borderSide: const BorderSide(
                                                    color: AppColors.brightYellow,
                                                    width: 2,
                                                  ),
                                                ),
                                                errorBorder: OutlineInputBorder(
                                                  borderRadius: BorderRadius.circular(8),
                                                  borderSide: const BorderSide(
                                                    color: Colors.red,
                                                    width: 1,
                                                  ),
                                                ),
                                              ),
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 16,
                                                fontWeight: FontWeight.w600,
                                                letterSpacing: 2,
                                              ),
                                              keyboardType: TextInputType.number,
                                              maxLength: 3,
                                              textAlign: TextAlign.center,
                                              buildCounter: (context, {required currentLength, required isFocused, maxLength}) => null,
                                              validator: (value) {
                                                if (value == null || value.isEmpty) return null;
                                                if (value.length != 3 || !RegExp(r'^\d{3}$').hasMatch(value)) {
                                                  return 'Must be 3 digits';
                                                }
                                                return null;
                                              },
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          if (_numberControllers.length > 1)
                                            IconButton(
                                              icon: const Icon(Icons.delete_outline, color: Colors.red, size: 22),
                                              onPressed: () => _removeNumberField(index),
                                              tooltip: 'Remove',
                                            )
                                          else
                                            const SizedBox(width: 48),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Footer Actions
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(20),
                ),
                border: Border(
                  top: BorderSide(
                    color: Colors.grey[800]!,
                    width: 1,
                  ),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isLoading ? null : () => Navigator.pop(context),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    ),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: _isLoading ? null : _submitWinningNumbers,
                    icon: _isLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.black,
                            ),
                          )
                        : const Icon(Icons.check, color: Colors.black, size: 20),
                    label: Text(
                      _isLoading ? 'Updating...' : 'Update Winners',
                      style: const TextStyle(
                        color: Colors.black,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.brightYellow,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      elevation: 2,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WinningNumberCard extends StatelessWidget {
  final WinningNumbers winner;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final Function(WinningNumbers) onViewWinners;

  const _WinningNumberCard({
    required this.winner,
    required this.onEdit,
    required this.onDelete,
    required this.onViewWinners,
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
                          onTap: () => onViewWinners(winner),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.visibility,
                                size: 14,
                                color: AppColors.brightYellow,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'View Winners',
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
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit, color: AppColors.brightYellow, size: 20),
                      onPressed: onEdit,
                      tooltip: 'Edit',
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                      onPressed: onDelete,
                      tooltip: 'Delete',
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

class WinnersListDialog extends StatelessWidget {
  final WinningNumbers winner;
  final Map<String, List<Submission>> winnersByNumber;

  const WinnersListDialog({
    super.key,
    required this.winner,
    required this.winnersByNumber,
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
    int totalWinners = 0;
    for (var submissions in winnersByNumber.values) {
      totalWinners += submissions.length;
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 600,
        constraints: const BoxConstraints(maxHeight: 700),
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
                          'Winners - ${_formatDate(winner.date)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$totalWinners winner(s) found',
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
              child: winnersByNumber.isEmpty
                  ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.info_outline, size: 64, color: Colors.grey),
                          SizedBox(height: 16),
                          Text(
                            'No winners found',
                            style: TextStyle(color: Colors.white, fontSize: 18),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'No submissions matched the winning numbers',
                            style: TextStyle(color: Colors.grey, fontSize: 14),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(20),
                      itemCount: winnersByNumber.length,
                      itemBuilder: (context, index) {
                        final entry = winnersByNumber.entries.elementAt(index);
                        final number = entry.key;
                        final submissions = entry.value;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: AppColors.cardBackground,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey[800]!),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Number Header - Compact
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: AppColors.brightYellow.withOpacity(0.1),
                                  borderRadius: const BorderRadius.only(
                                    topLeft: Radius.circular(8),
                                    topRight: Radius.circular(8),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    // Find rank for this number
                                    Builder(
                                      builder: (context) {
                                        final winningNumber = winner.numbers.firstWhere(
                                          (wn) => wn.number == number,
                                          orElse: () => winner.numbers.first,
                                        );
                                        return Text(
                                          '#${winningNumber.rank}',
                                          style: TextStyle(
                                            color: Colors.grey[400],
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        );
                                      },
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppColors.brightYellow,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        number,
                                        style: const TextStyle(
                                          color: Colors.black,
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 2,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${submissions.length} winner(s)',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              // Winners List - Compact
                              ...submissions.asMap().entries.map((entry) {
                                final index = entry.key;
                                final submission = entry.value;
                                return Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    border: index < submissions.length - 1
                                        ? Border(
                                            bottom: BorderSide(
                                              color: Colors.grey[800]!,
                                              width: 0.5,
                                            ),
                                          )
                                        : null,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.person,
                                        color: Colors.grey[400],
                                        size: 16,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Row(
                                          children: [
                                            if (submission.userName != null)
                                              Text(
                                                submission.userName!,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            if (submission.userMobile != null) ...[
                                              const SizedBox(width: 8),
                                              Text(
                                                '•',
                                                style: TextStyle(color: Colors.grey[600]),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                submission.userMobile!,
                                                style: TextStyle(
                                                  color: Colors.grey[400],
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      if (submission.count > 1)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.brightYellow.withOpacity(0.2),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            '×${submission.count}',
                                            style: const TextStyle(
                                              color: AppColors.brightYellow,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ],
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


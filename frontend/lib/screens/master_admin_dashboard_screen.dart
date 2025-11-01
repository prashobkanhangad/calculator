import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/api_service.dart';
import '../config/api_config.dart';
import '../models/user.dart';
import '../models/submission.dart';
import '../config/colors.dart';
import 'admin_users_screen.dart';

class MasterAdminDashboardScreen extends StatefulWidget {
  const MasterAdminDashboardScreen({super.key});

  @override
  State<MasterAdminDashboardScreen> createState() => _MasterAdminDashboardScreenState();
}

class _MasterAdminDashboardScreenState extends State<MasterAdminDashboardScreen> {
  final ApiService _api = ApiService();
  List<User> _admins = [];
  List<Submission> _submissions = [];
  List<Submission> _filteredSubmissions = [];
  bool _isLoading = true;
  bool _isLoadingSubmissions = false;
  int _selectedIndex = 0;
  String _selectedFilter = 'all'; // 'all', 'today', 'this_week', 'this_month'
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();

    _loadAdmins();
    _loadSubmissions();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadAdmins() async {
    setState(() => _isLoading = true);
    try {
      final response = await _api.get('${ApiConfig.users}?role=admin&limit=100');
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        // Handle both old and new API response formats
        final List<dynamic> usersData = data is List ? data : data['users'];
        setState(() {
          _admins = usersData.map((json) => User.fromJson(json)).toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadSubmissions() async {
    setState(() => _isLoadingSubmissions = true);
    try {
      // Fetch all submissions without date filter for master admin
      final url = '${ApiConfig.submissions}?limit=1000';

      final response = await _api.get(url);


      
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);

        setState(() {
          _submissions = data.map((json) {
            try {
              return Submission.fromJson(json);
            } catch (e) {


              return null;
            }
          }).whereType<Submission>().toList();

          _applyFilters();
          _isLoadingSubmissions = false;
        });
      } else {

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to load submissions: ${response.statusCode}')),
          );
        }
        setState(() => _isLoadingSubmissions = false);
      }
    } catch (e) {

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading submissions: $e')),
        );
      }
      setState(() => _isLoadingSubmissions = false);
    }
  }

  void _applyFilters() {
    setState(() {
      _filteredSubmissions = _submissions.where((submission) {
        // Date filter
        final now = DateTime.now();
        final submissionDate = submission.createdAt;
        
        bool dateMatches = true;
        if (_selectedFilter == 'today') {
          dateMatches = submissionDate.year == now.year &&
                      submissionDate.month == now.month &&
                      submissionDate.day == now.day;
        } else if (_selectedFilter == 'this_week') {
          final weekAgo = now.subtract(const Duration(days: 7));
          dateMatches = submissionDate.isAfter(weekAgo);
        } else if (_selectedFilter == 'this_month') {
          dateMatches = submissionDate.year == now.year &&
                      submissionDate.month == now.month;
        }

        // Search filter
        final matchesSearch = _searchQuery.isEmpty ||
            submission.number.contains(_searchQuery) ||
            submission.submissionType.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            submission.status.toLowerCase().contains(_searchQuery.toLowerCase());

        return dateMatches && matchesSearch;
      }).toList();
    });
  }

  Future<void> _createAdmin() async {
    final result = await showDialog(
      context: context,
      builder: (context) => const CreateAdminDialog(),
    );

    if (result == true) {
      _loadAdmins();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Master Admin'),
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
          ? _buildAdminsTab() 
          : _selectedIndex == 1
              ? _buildSubmissionsTab()
              : _buildAnalyticsTab(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.admin_panel_settings), label: 'Admins'),
          NavigationDestination(icon: Icon(Icons.list_alt), label: 'Submissions'),
          NavigationDestination(icon: Icon(Icons.analytics), label: 'Analytics'),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createAdmin,
        icon: const Icon(Icons.add, color: Colors.black),
        label: const Text('Create Admin', style: TextStyle(color: Colors.black)),
        backgroundColor: AppColors.brightYellow,
      ),
    );
  }

  Widget _buildAdminsTab() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.black, AppColors.darkCharcoal],
            ),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10),
            ],
          ),
          child: SafeArea(
            child: Row(
              children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.gold.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.shield, size: 32, color: AppColors.brightYellow),
            ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Master Admin Dashboard',
                        style: TextStyle(color: AppColors.brightYellow, fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      const Text(
                        'Managing Admin Users',
                        style: TextStyle(color: AppColors.brightYellow, fontSize: 14, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: _admins.isEmpty
              ? const Center(child: Text('No admins found'))
              : ListView.builder(
                  itemCount: _admins.length,
                  padding: const EdgeInsets.all(16),
                  itemBuilder: (context, index) {
                    return _AdminCard(
                      admin: _admins[index],
                      onDelete: () => _loadAdmins(),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => AdminUsersScreen(admin: _admins[index]),
                          ),
                        );
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildSubmissionsTab() {
    return Column(
      children: [
        // Header with stats
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.black, AppColors.darkCharcoal],
            ),
          ),
          child: SafeArea(
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.list_alt, size: 32, color: Colors.blue),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'All Submissions',
                        style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'Showing: ${_filteredSubmissions.length} of ${_submissions.length}',
                        style: TextStyle(color: Colors.grey[400], fontSize: 14),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.refresh, color: Colors.white),
                  onPressed: _loadSubmissions,
                  tooltip: 'Refresh submissions',
                ),
              ],
            ),
          ),
        ),
        // Search and filter bar
        Container(
          padding: const EdgeInsets.all(16),
          color: AppColors.darkCharcoal,
          child: Column(
            children: [
              // Search bar
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search by number, type, or status...',
                  hintStyle: TextStyle(color: Colors.grey[600]),
                  prefixIcon: const Icon(Icons.search, color: AppColors.brightYellow),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, color: Colors.grey),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                            _applyFilters();
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: Colors.grey[900],
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey[700]!),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey[700]!),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.brightYellow, width: 2),
                  ),
                ),
                style: const TextStyle(color: Colors.white),
                onChanged: (value) {
                  setState(() => _searchQuery = value);
                  _applyFilters();
                },
              ),
              const SizedBox(height: 12),
              // Filter chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _FilterChip(
                      label: 'All',
                      isSelected: _selectedFilter == 'all',
                      onSelected: () {
                        setState(() => _selectedFilter = 'all');
                        _applyFilters();
                      },
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Today',
                      isSelected: _selectedFilter == 'today',
                      onSelected: () {
                        setState(() => _selectedFilter = 'today');
                        _applyFilters();
                      },
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'This Week',
                      isSelected: _selectedFilter == 'this_week',
                      onSelected: () {
                        setState(() => _selectedFilter = 'this_week');
                        _applyFilters();
                      },
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'This Month',
                      isSelected: _selectedFilter == 'this_month',
                      onSelected: () {
                        setState(() => _selectedFilter = 'this_month');
                        _applyFilters();
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // Submissions list
        Expanded(
          child: _isLoadingSubmissions
              ? const Center(child: CircularProgressIndicator())
              : _filteredSubmissions.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.inbox, size: 64, color: Colors.grey[600]),
                          const SizedBox(height: 16),
                          Text(
                            'No submissions found',
                            style: TextStyle(color: Colors.grey[400], fontSize: 16),
                          ),
                          if (_searchQuery.isNotEmpty || _selectedFilter != 'all')
                            TextButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _searchQuery = '';
                                  _selectedFilter = 'all';
                                });
                                _applyFilters();
                              },
                              child: const Text('Clear filters'),
                            ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadSubmissions,
                      child: ListView.builder(
                        itemCount: _filteredSubmissions.length,
                        padding: const EdgeInsets.all(16),
                        itemBuilder: (context, index) {
                          return _SubmissionCard(submission: _filteredSubmissions[index]);
                        },
                      ),
                    ),
        ),
      ],
    );
  }

  Widget _buildAnalyticsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _StatCard(
          title: 'Total Admins',
          value: _admins.length.toString(),
          icon: Icons.admin_panel_settings,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: 16),
        _StatCard(
          title: 'Active Admins',
          value: _admins.where((a) => a.status == 'active').length.toString(),
          icon: Icons.check_circle,
          color: Colors.green,
        ),
        const SizedBox(height: 16),
        _StatCard(
          title: 'Today\'s Submissions',
          value: _submissions.length.toString(),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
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
                      Text(
                        '₹${submission.amount}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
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
                          _Badge(
                            text: submission.submissionType,
                            color: Colors.purple,
                          ),
                          const SizedBox(width: 8),
                          _Badge(
                            text: submission.status,
                            color: submission.status == 'paid' ? Colors.green : Colors.orange,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _formatDate(submission.createdAt),
                      style: TextStyle(color: Colors.grey[400], fontSize: 11),
                    ),
                    Text(
                      _formatTime(submission.createdAt),
                      style: TextStyle(color: Colors.grey[500], fontSize: 10),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays == 0) {
      return 'Today';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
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
      return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    }
  }
}

class _AdminCard extends StatelessWidget {
  final User admin;
  final VoidCallback onDelete;
  final VoidCallback onTap;

  const _AdminCard({
    required this.admin,
    required this.onDelete,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      color: AppColors.cardBackground,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.secondary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.admin_panel_settings,
                  color: Theme.of(context).colorScheme.secondary,
                  size: 32,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(admin.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                    const SizedBox(height: 4),
                    if (admin.unlockNumber != null)
                      Text('Unlock: ${admin.unlockNumber}', style: TextStyle(color: Colors.grey[400], fontSize: 14)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        _Badge(
                          text: admin.role,
                          color: Theme.of(context).colorScheme.secondary,
                        ),
                        const SizedBox(width: 8),
                        _Badge(
                          text: admin.status,
                          color: admin.status == 'active' ? Colors.green : Colors.red,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                color: AppColors.brightYellow,
                size: 20,
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.delete, color: Colors.red),
                onPressed: () => onDelete(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onSelected;

  const _FilterChip({
    required this.label,
    required this.isSelected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onSelected(),
      selectedColor: AppColors.brightYellow,
      labelStyle: TextStyle(
        color: isSelected ? Colors.black : Colors.white,
        fontWeight: FontWeight.w600,
      ),
      backgroundColor: Colors.grey[800],
      checkmarkColor: Colors.black,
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
        style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({required this.title, required this.value, required this.icon, required this.color});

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
                color: color == Colors.green ? Colors.green.withOpacity(0.2)
                    : color == Colors.red ? Colors.red.withOpacity(0.2)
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
                  Text(title, style: TextStyle(color: Colors.grey[400], fontSize: 14)),
                  const SizedBox(height: 4),
                  Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CreateAdminDialog extends StatefulWidget {
  const CreateAdminDialog({super.key});

  @override
  State<CreateAdminDialog> createState() => _CreateAdminDialogState();
}

class _CreateAdminDialogState extends State<CreateAdminDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _unlockNumberController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _unlockNumberController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _createAdmin() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      final ApiService _api = ApiService();
      final response = await _api.post(ApiConfig.users, {
        'name': _nameController.text,
        'unlock_number': int.parse(_unlockNumberController.text),
        'password': _passwordController.text,
        'role': 'admin',
      });

      if (response.statusCode == 201) {
        if (mounted) {
          Navigator.pop(context, true);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Admin created successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        // Parse error response
        String errorMessage = 'Failed to create admin';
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          const Icon(Icons.admin_panel_settings, color: AppColors.brightYellow),
          const SizedBox(width: 8),
          const Text('Create New Admin'),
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
                  labelText: 'Name',
                  prefixIcon: Icon(Icons.person),
                ),
                validator: (value) => value?.isEmpty ?? true ? 'Required' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _unlockNumberController,
                decoration: const InputDecoration(
                  labelText: 'Unlock Number',
                  prefixIcon: Icon(Icons.lock_open),
                  hintText: 'Enter unlock number',
                ),
                keyboardType: TextInputType.number,
                validator: (value) {
                  if (value?.isEmpty ?? true) return 'Required';
                  if (int.tryParse(value!) == null) return 'Must be a number';
                  return null;
                },
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _passwordController,
                decoration: const InputDecoration(
                  labelText: 'Password',
                  prefixIcon: Icon(Icons.lock),
                ),
                obscureText: true,
                validator: (value) => value?.isEmpty ?? true ? 'Required' : null,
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
        ElevatedButton(
          onPressed: _isLoading ? null : _createAdmin,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.brightYellow,
          ),
          child: _isLoading ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ) : const Text(
            'Create',
            style: TextStyle(color: Colors.black),
          ),
        ),
      ],
    );
  }
}


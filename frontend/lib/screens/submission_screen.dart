import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../config/api_config.dart';
import '../config/colors.dart';

class SubmissionScreen extends StatefulWidget {
  final String? preSelectedNumber;
  final String? submissionType;

  const SubmissionScreen({
    super.key,
    this.preSelectedNumber,
    this.submissionType,
  });

  @override
  State<SubmissionScreen> createState() => _SubmissionScreenState();
}

class NumberEntry {
  final TextEditingController numberController;
  final TextEditingController countController;
  final GlobalKey<FormFieldState> numberFieldKey;
  final GlobalKey<FormFieldState> countFieldKey;

  NumberEntry() 
    : numberController = TextEditingController(),
      countController = TextEditingController(text: '1'),
      numberFieldKey = GlobalKey<FormFieldState>(),
      countFieldKey = GlobalKey<FormFieldState>();

  void dispose() {
    numberController.dispose();
    countController.dispose();
  }
}

class _SubmissionScreenState extends State<SubmissionScreen> {
  final _formKey = GlobalKey<FormState>();
  final ApiService _api = ApiService();
  String _submissionType = 'manual';
  bool _isLoading = false;
  List<NumberEntry> _numberEntries = [];

  @override
  void initState() {
    super.initState();
    if (widget.submissionType != null) {
      _submissionType = widget.submissionType!;
    }
    _addNumberEntry();
  }

  @override
  void dispose() {
    for (var entry in _numberEntries) {
      entry.dispose();
    }
    super.dispose();
  }
  
  void _addNumberEntry() {
    setState(() {
      final entry = NumberEntry();
      if (widget.preSelectedNumber != null && _numberEntries.isEmpty) {
        entry.numberController.text = widget.preSelectedNumber!;
      }
      _numberEntries.add(entry);
    });
  }
  
  void _removeNumberEntry(int index) {
    if (_numberEntries.length > 1) {
      setState(() {
        _numberEntries[index].dispose();
        _numberEntries.removeAt(index);
      });
    }
  }
  
  int _getTotalCost() {
    int total = 0;
    for (var entry in _numberEntries) {
      final number = entry.numberController.text.trim();
      if (RegExp(r'^\d{3}$').hasMatch(number)) {
        int count = int.tryParse(entry.countController.text.trim()) ?? 1;
        if (count > 0 && count <= 100) {
          total += count * 10;
        }
      }
    }
    return total;
  }
  
  List<Map<String, dynamic>> _getAllNumbersWithCount() {
    List<Map<String, dynamic>> submissions = [];
    for (var entry in _numberEntries) {
      final number = entry.numberController.text.trim();
      if (RegExp(r'^\d{3}$').hasMatch(number)) {
        int count = int.tryParse(entry.countController.text.trim()) ?? 1;
        if (count > 0 && count <= 100) {
          submissions.add({
            'number': number,
            'count': count,
          });
        }
      }
    }
    return submissions;
  }
  
  int _getTotalSubmissionsCount() {
    int total = 0;
    for (var entry in _numberEntries) {
      final number = entry.numberController.text.trim();
      if (RegExp(r'^\d{3}$').hasMatch(number)) {
        int count = int.tryParse(entry.countController.text.trim()) ?? 1;
        if (count > 0 && count <= 100) {
          total += count;
        }
      }
    }
    return total;
  }

  Future<void> _submitNumber() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final submissions = _getAllNumbersWithCount();
      if (submissions.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter at least one number')),
        );
        setState(() => _isLoading = false);
        return;
      }

      // Submit each number with its count to the API
      int totalSubmissionsCount = 0;
      int failedEntries = 0;
      String? errorMessage;

      for (var submission in submissions) {
        try {
          final response = await _api.post(ApiConfig.submissions, {
            'number': submission['number'],
            'count': submission['count'],
            'submission_type': _submissionType,
          });

          if (response.statusCode == 201) {
            totalSubmissionsCount += submission['count'] as int;
          } else {
            failedEntries++;
            if (errorMessage == null) {
              final errorData = response.body;
              errorMessage = errorData.isNotEmpty ? errorData : 'Submission failed';
            }
          }
        } catch (e) {
          failedEntries++;
          if (errorMessage == null) {
            errorMessage = e.toString();
          }
        }
      }

      if (mounted) {
        if (failedEntries == 0) {
          // All successful
          final totalAmount = _getTotalCost();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('$totalSubmissionsCount submission(s) successful! ₹$totalAmount deducted'),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context, true); // Return true to indicate success
        } else if (totalSubmissionsCount > 0 && failedEntries > 0) {
          // Partial success
          final totalAmount = totalSubmissionsCount * 10;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('$totalSubmissionsCount successful, $failedEntries failed. ₹$totalAmount deducted'),
              backgroundColor: Colors.orange,
            ),
          );
        } else {
          // All failed
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Submission failed: ${errorMessage ?? "Unknown error"}'),
              backgroundColor: Colors.red,
            ),
          );
        }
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
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Widget _buildNumberEntry(int index) {
    final entry = _numberEntries[index];
    return Card(
      color: AppColors.cardBackground,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Entry ${index + 1}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: AppColors.brightYellow,
                  ),
                ),
                const Spacer(),
                if (_numberEntries.length > 1)
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 20, color: Colors.red),
                    onPressed: () => _removeNumberEntry(index),
                    tooltip: 'Remove this entry',
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: entry.numberController,
                    key: entry.numberFieldKey,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: '3-digit Number',
                      labelStyle: TextStyle(color: Colors.grey[400]),
                      hintText: '123',
                      hintStyle: TextStyle(color: Colors.grey[600]),
                      prefixIcon: const Icon(Icons.confirmation_number, size: 20, color: AppColors.brightYellow),
                      isDense: true,
                      counterText: '',
                      filled: true,
                      fillColor: Colors.grey[900],
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Colors.grey[700]!),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Colors.grey[700]!),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: AppColors.brightYellow, width: 2),
                      ),
                      errorBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Colors.red),
                      ),
                      focusedErrorBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Colors.red, width: 2),
                      ),
                    ),
                    keyboardType: TextInputType.number,
                    maxLength: 3,
                    onChanged: (value) {
                      // Trigger form validation on change
                      entry.numberFieldKey.currentState?.validate();
                      setState(() {}); // Update cost calculation
                    },
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Required';
                      }
                      if (!RegExp(r'^\d{3}$').hasMatch(value)) {
                        return 'Must be 3 digits';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: entry.countController,
                    key: entry.countFieldKey,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Count',
                      labelStyle: TextStyle(color: Colors.grey[400]),
                      hintText: '1',
                      hintStyle: TextStyle(color: Colors.grey[600]),
                      prefixIcon: const Icon(Icons.add_circle_outline, size: 20, color: AppColors.brightYellow),
                      isDense: true,
                      filled: true,
                      fillColor: Colors.grey[900],
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Colors.grey[700]!),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Colors.grey[700]!),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: AppColors.brightYellow, width: 2),
                      ),
                      errorBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Colors.red),
                      ),
                      focusedErrorBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Colors.red, width: 2),
                      ),
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (value) {
                      // Trigger form validation on change
                      entry.countFieldKey.currentState?.validate();
                      setState(() {}); // Update cost calculation
                    },
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Required';
                      }
                      final count = int.tryParse(value);
                      if (count == null || count < 1) {
                        return 'Must be ≥1';
                      }
                      if (count > 100) {
                        return 'Max 100';
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalCost = _getTotalCost();
    final validNumbersCount = _getTotalSubmissionsCount();

    return Scaffold(
      backgroundColor: AppColors.black,
      appBar: AppBar(
        backgroundColor: AppColors.darkCharcoal,
        title: const Text('Submit Number', style: TextStyle(color: AppColors.brightYellow)),
        iconTheme: const IconThemeData(color: AppColors.brightYellow),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Card(
                color: AppColors.cardBackground,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Submit Multiple Numbers',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.brightYellow,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Each submission costs ₹10',
                        style: TextStyle(color: Colors.grey[400]),
                      ),
                      const SizedBox(height: 24),
                      
                      // Number Entries
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Number Entries (${_numberEntries.length})',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          IconButton(
                            onPressed: _addNumberEntry,
                            icon: const Icon(Icons.add_circle_outline, color: AppColors.brightYellow),
                            tooltip: 'Add another number entry',
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      
                      // List of number entries
                      ...List.generate(
                        _numberEntries.length,
                        (index) => Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: _buildNumberEntry(index),
                        ),
                      ),
                      
                      const SizedBox(height: 16),
                      
                      // Total cost display
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.brightYellow.withOpacity(0.1),
                          border: Border.all(color: AppColors.brightYellow.withOpacity(0.3)),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Total Submissions',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white,
                                  ),
                                ),
                                Text(
                                  '$validNumbersCount submission${validNumbersCount == 1 ? '' : 's'}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[400],
                                  ),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                const Text(
                                  'Total Cost',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white,
                                  ),
                                ),
                                Text(
                                  '₹$totalCost',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.brightYellow,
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
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isLoading ? null : _submitNumber,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: validNumbersCount > 0 ? AppColors.brightYellow : Colors.grey,
                    foregroundColor: validNumbersCount > 0 ? Colors.black : Colors.white,
                    elevation: 2,
                  ),
                  icon: _isLoading 
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                        )
                      : const Icon(Icons.send),
                  label: _isLoading
                      ? const Text('Submitting...')
                      : Text('Submit $validNumbersCount submission${validNumbersCount == 1 ? '' : 's'} (₹$totalCost)'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


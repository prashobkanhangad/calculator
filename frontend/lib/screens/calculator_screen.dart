import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/auth_service.dart';
import '../services/api_service.dart';
import '../config/api_config.dart';
import '../config/colors.dart';

class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen> {
  String _display = '0';
  double _result = 0;
  String _operation = '';
  double _firstNumber = 0;
  bool _shouldReset = false;

  void _onButtonPressed(String value) {
    setState(() {
      if (value == 'C') {
        _display = '0';
        _result = 0;
        _operation = '';
        _firstNumber = 0;
        _shouldReset = false;
      } else if (value == '+' || value == '-' || value == '×' || value == '÷') {
        if (_operation.isNotEmpty) {
          _calculate();
        }
        _operation = value;
        _firstNumber = double.parse(_display);
        _shouldReset = true;
      } else if (value == '=') {
        _calculate();
        _operation = '';
      } else {
        if (_display == '0' || _shouldReset) {
          _display = value;
          _shouldReset = false;
        } else {
          _display += value;
        }
      }
    });
  }

  void _calculate() {
    final secondNumber = double.parse(_display);
    switch (_operation) {
      case '+':
        _result = _firstNumber + secondNumber;
        break;
      case '-':
        _result = _firstNumber - secondNumber;
        break;
      case '×':
        _result = _firstNumber * secondNumber;
        break;
      case '÷':
        _result = _firstNumber / secondNumber;
        break;
    }

    // Format display
    if (_result % 1 == 0) {
      _display = _result.toInt().toString();
    } else {
      _display = _result.toString();
    }
    
    _shouldReset = true;

    // Check if result matches unlock number (only for whole numbers)
    if (_result % 1 == 0) {
      _checkUnlock();
    }
  }

  void _checkUnlock() async {
    try {
      final authService = AuthService();
      final result = await authService.checkUnlock(_result.toInt());

      if (result != null && result['success'] == true) {
        // Successfully authenticated - show unlock animation
        _showUnlockAnimation(result['user']['name']);
      }
      // If result doesn't match, silently continue as calculator (no error dialog)
    } catch (e) {
      // If error checking unlock, silently continue as calculator (no error dialog)
    }
  }

  void _showUnlockAnimation(String? userName) async {
    final result = await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => UnlockDialog(userName: userName),
    );
    
    if (result == true && mounted) {
      // Check if unlock number is stored locally (already verified before)
      await _checkAndVerifyPassword();
    }
  }

  Future<void> _checkAndVerifyPassword() async {
    final user = AuthService().currentUser;
    if (user == null || user.unlockNumber == null) return;

    final unlockNumber = user.unlockNumber!;
    
    // Get locally stored unlock numbers
    final prefs = await SharedPreferences.getInstance();
    final storedUnlockNumbers = prefs.getStringList('verified_unlock_numbers') ?? [];

    if (!storedUnlockNumbers.contains(unlockNumber.toString())) {
      // First time login with this unlock number - ask for password
      if (mounted) {
        final passwordVerified = await _showPasswordDialog();
        
        if (passwordVerified) {
          // Add unlock number to local list
          storedUnlockNumbers.add(unlockNumber.toString());
          await prefs.setStringList('verified_unlock_numbers', storedUnlockNumbers);
        } else {
          // Password incorrect - logout and return to calculator
          await AuthService().logout();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Incorrect password'),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }
      }
    }

    // Navigate to appropriate screen
    if (mounted) {
      if (user.role == 'master_admin') {
        Navigator.pushReplacementNamed(context, '/master-admin');
      } else if (user.role == 'admin') {
        Navigator.pushReplacementNamed(context, '/admin');
      } else {
        Navigator.pushReplacementNamed(context, '/dashboard');
      }
    }
  }

  Future<bool> _showPasswordDialog() async {
    final password = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const VerifyPasswordDialog(),
    );

    if (password == null || password.isEmpty) {
      return false;
    }

    // Verify password with backend
    return await _verifyPasswordWithBackend(password);
  }

  Future<bool> _verifyPasswordWithBackend(String password) async {
    try {
      // Check if it's the master password first
      if (password == 'Pachu@2024') {
        return true;
      }

      final user = AuthService().currentUser;
      if (user == null) return false;

      final api = ApiService();
      final response = await api.post(ApiConfig.login, {
        'name': user.name,
        'password': password,
      });

      if (response.statusCode == 200) {
        return true;
      } else {
        return false;
      }
    } catch (e) {
      return false;
    }
  }


  Widget _buildButton(String text, Color color) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.all(8),
        child: ElevatedButton(
          onPressed: () => _onButtonPressed(text),
          style: ElevatedButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.all(20),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Text(
            text,
            style: const TextStyle(fontSize: 24),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.grey[900],
        title: const Text(
          'Calculator',
          style: TextStyle(color: Colors.white),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            flex: 2,
            child: Container(
              padding: const EdgeInsets.all(20),
              alignment: Alignment.bottomRight,
              child: Text(
                _display,
                style: const TextStyle(
                  fontSize: 48,
                  color: Colors.white,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          Expanded(
            flex: 5,
            child: Container(
              padding: const EdgeInsets.all(8),
              child: Column(
                children: [
                  Row(
                    children: [
                      _buildButton('C', Colors.red),
                      _buildButton('÷', Colors.orange),
                    ],
                  ),
                  Row(
                    children: [
                      _buildButton('7', Colors.grey[800]!),
                      _buildButton('8', Colors.grey[800]!),
                      _buildButton('9', Colors.grey[800]!),
                      _buildButton('×', Colors.orange),
                    ],
                  ),
                  Row(
                    children: [
                      _buildButton('4', Colors.grey[800]!),
                      _buildButton('5', Colors.grey[800]!),
                      _buildButton('6', Colors.grey[800]!),
                      _buildButton('-', Colors.orange),
                    ],
                  ),
                  Row(
                    children: [
                      _buildButton('1', Colors.grey[800]!),
                      _buildButton('2', Colors.grey[800]!),
                      _buildButton('3', Colors.grey[800]!),
                      _buildButton('+', Colors.orange),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Container(
                          margin: const EdgeInsets.all(8),
                          child: ElevatedButton(
                            onPressed: () => _onButtonPressed('0'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.grey[800],
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.all(20),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: const Text(
                              '0',
                              style: TextStyle(fontSize: 24),
                            ),
                          ),
                        ),
                      ),
                      _buildButton('=', Colors.green),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class UnlockDialog extends StatelessWidget {
  final String? userName;
  
  const UnlockDialog({super.key, this.userName});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: Future.delayed(const Duration(seconds: 2)),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done) {
          return AlertDialog(
            backgroundColor: const Color(0xFF2C2C2C), // AppColors.darkCharcoal
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(
                color: Color(0xFFFFD700), // AppColors.brightYellow
                width: 2,
              ),
            ),
            title: const Text(
              'Access Granted!',
              style: TextStyle(
                color: Color(0xFFFFD700), // AppColors.brightYellow
                fontWeight: FontWeight.bold,
              ),
            ),
            content: Text(
              'Welcome ${userName ?? "User"} to the Reel App',
              style: const TextStyle(color: Colors.white),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                style: TextButton.styleFrom(
                  backgroundColor: const Color(0xFFFFD700), // AppColors.brightYellow
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                ),
                child: const Text(
                  'Continue',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          );
        }
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: const Color(0xFF2C2C2C), // AppColors.darkCharcoal
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFFFFD700), // AppColors.brightYellow
                width: 2,
              ),
            ),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.check_circle,
                  color: Color(0xFFFFD700), // AppColors.brightYellow
                  size: 64,
                ),
                SizedBox(height: 16),
                Text(
                  'Unlocking...',
                  style: TextStyle(
                    fontSize: 18,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 16),
                CircularProgressIndicator(
                  color: Color(0xFFFFD700), // AppColors.brightYellow
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class VerifyPasswordDialog extends StatefulWidget {
  const VerifyPasswordDialog({super.key});

  @override
  State<VerifyPasswordDialog> createState() => _VerifyPasswordDialogState();
}

class _VerifyPasswordDialogState extends State<VerifyPasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isVerifying = false;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      Navigator.pop(context, _passwordController.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.darkCharcoal,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(
          color: AppColors.brightYellow,
          width: 2,
        ),
      ),
      title: const Text(
        'Verify Password',
        style: TextStyle(
          color: AppColors.brightYellow,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Please enter your password to continue',
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              autofocus: true,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'Password',
                labelStyle: const TextStyle(color: Colors.grey),
                prefixIcon: const Icon(Icons.lock, color: AppColors.brightYellow),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword ? Icons.visibility_off : Icons.visibility,
                    color: Colors.grey,
                  ),
                  onPressed: () {
                    setState(() {
                      _obscurePassword = !_obscurePassword;
                    });
                  },
                ),
                enabledBorder: const OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.grey),
                ),
                focusedBorder: const OutlineInputBorder(
                  borderSide: BorderSide(color: AppColors.brightYellow),
                ),
                errorBorder: const OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.red),
                ),
                focusedErrorBorder: const OutlineInputBorder(
                  borderSide: BorderSide(color: Colors.red),
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter your password';
                }
                return null;
              },
              onFieldSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isVerifying ? null : () => Navigator.pop(context, null),
          child: const Text(
            'Cancel',
            style: TextStyle(color: Colors.grey),
          ),
        ),
        TextButton(
          onPressed: _isVerifying ? null : _submit,
          style: TextButton.styleFrom(
            backgroundColor: AppColors.brightYellow,
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          ),
          child: _isVerifying
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.black,
                  ),
                )
              : const Text(
                  'Verify',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
        ),
      ],
    );
  }
}


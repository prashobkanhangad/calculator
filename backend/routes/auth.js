const express = require('express');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const User = require('../models/User');
const { auth } = require('../middleware/auth');

const router = express.Router();

// Register
router.post('/register', async (req, res) => {
  try {
    const { name, password, role, created_by, unlock_number } = req.body;

    if (!name || !password) {
      return res.status(400).json({ error: 'Name and password required' });
    }

    // Check if unlock_number already exists (if provided)
    if (unlock_number) {
      const existingUserWithUnlock = await User.findOne({ unlock_number });
      if (existingUserWithUnlock) {
        return res.status(400).json({ error: 'This unlock number is already in use' });
      }
    }

    const password_hash = await bcrypt.hash(password, 10);

    const user = await User.create({
      name,
      password_hash,
      role: role || 'user',
      created_by: created_by || null,
      unlock_number: unlock_number || null
    });

    const token = jwt.sign(
      { id: user._id.toString(), role: user.role },
      process.env.JWT_SECRET,
      { expiresIn: process.env.JWT_EXPIRE }
    );

    res.status(201).json({
      message: 'User created successfully',
      token,
      user: {
        id: user._id.toString(),
        name: user.name,
        role: user.role,
        unlock_number: user.unlock_number
      }
    });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Login - using name and password
router.post('/login', async (req, res) => {
  try {
    const { name, password } = req.body;

    if (!name || !password) {
      return res.status(400).json({ error: 'Name and password required' });
    }

    const user = await User.findOne({ name });
    if (!user) {
      return res.status(401).json({ error: 'Invalid credentials' });
    }

    if (user.status !== 'active') {
      return res.status(403).json({ error: 'Account is suspended' });
    }

    const isMatch = await bcrypt.compare(password, user.password_hash);
    if (!isMatch) {
      return res.status(401).json({ error: 'Invalid credentials' });
    }

    const token = jwt.sign(
      { id: user._id.toString(), role: user.role },
      process.env.JWT_SECRET,
      { expiresIn: process.env.JWT_EXPIRE }
    );

    res.json({
      message: 'Login successful',
      token,
      user: {
        id: user._id.toString(),
        name: user.name,
        role: user.role,
        unlock_number: user.unlock_number
      }
    });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Check unlock number - calculator login
router.post('/check-unlock', async (req, res) => {
  try {
    const { result } = req.body;

    if (!result) {
      return res.status(400).json({ error: 'Result required' });
    }

    const resultNum = parseInt(result);

    // Find user with matching unlock_number
    const user = await User.findOne({ unlock_number: resultNum, status: 'active' });

    if (user) {
      // Generate token for this user
      const token = jwt.sign(
        { id: user._id.toString(), role: user.role },
        process.env.JWT_SECRET,
        { expiresIn: process.env.JWT_EXPIRE }
      );

      res.json({
        success: true,
        message: 'Access Granted',
        token,
        user: {
          id: user._id.toString(),
          name: user.name,
          role: user.role,
          unlock_number: user.unlock_number
        }
      });
    } else {
      res.status(401).json({
        success: false,
        message: 'Invalid unlock code'
      });
    }
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Get current user
router.get('/me', auth, async (req, res) => {
  try {
    const user = await User.findById(req.user._id).select('-password_hash');
    res.json(user);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

module.exports = router;


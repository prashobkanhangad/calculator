const express = require('express');
const bcrypt = require('bcryptjs');
const User = require('../models/User');
const Submission = require('../models/Submission');
const { auth, authorize } = require('../middleware/auth');

const router = express.Router();

// Get all users (admin and master admin only)
router.get('/', auth, authorize('admin', 'master_admin'), async (req, res) => {
  try {
    const { role, created_by_id, page = 1, limit = 50 } = req.query;
    
    let query = {};
    
    if (req.user.role === 'admin') {
      // Admin can only see users they created
      query.created_by = req.user._id;
    } else if (req.user.role === 'master_admin') {
      // Master admin can see all
      if (role) query.role = role;
      if (created_by_id) query.created_by = created_by_id;
    }

    const pageNum = parseInt(page);
    const limitNum = parseInt(limit);
    const skip = (pageNum - 1) * limitNum;

    const totalCount = await User.countDocuments(query);

    const users = await User.find(query)
      .select('-password_hash')
      .sort({ created_at: -1 })
      .skip(skip)
      .limit(limitNum);

    // Transform users to include 'id' instead of '_id'
    const transformedUsers = users.map(user => ({
      id: user._id.toString(),
      name: user.name,
      mobile: user.mobile,
      role: user.role,
      created_by: user.created_by,
      unlock_number: user.unlock_number,
      status: user.status,
      created_at: user.created_at
    }));

    res.json({
      users: transformedUsers,
      pagination: {
        total: totalCount,
        page: pageNum,
        limit: limitNum,
        totalPages: Math.ceil(totalCount / limitNum)
      }
    });
  } catch (error) {
    console.error('❌ Error in GET /users:', error);
    console.error('Error stack:', error.stack);
    res.status(500).json({ error: error.message });
  }
});

// Get single user
router.get('/:id', auth, async (req, res) => {
  try {
    const user = await User.findById(req.params.id).select('-password_hash');
    
    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    // Check permissions
    if (req.user.role !== 'master_admin' && 
        req.user.role !== 'admin' && 
        user._id.toString() !== req.user._id.toString()) {
      return res.status(403).json({ error: 'Access denied' });
    }

    // Transform to include 'id' instead of '_id'
    const transformedUser = {
      id: user._id.toString(),
      name: user.name,
      mobile: user.mobile,
      role: user.role,
      created_by: user.created_by,
      unlock_number: user.unlock_number,
      status: user.status,
      created_at: user.created_at
    };

    res.json(transformedUser);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Create user (admin and master admin)
router.post('/', auth, authorize('admin', 'master_admin'), async (req, res) => {
  try {
    const { name, mobile, password, role, unlock_number } = req.body;

    if (!name || !password) {
      return res.status(400).json({ error: 'Name and password required' });
    }

    // Role restrictions
    let finalRole = role || 'user';
    if (req.user.role === 'admin' && finalRole === 'master_admin') {
      return res.status(403).json({ error: 'Cannot create master admin' });
    }

    // For admin role, unlock_number is required
    if (finalRole === 'admin' && !unlock_number) {
      return res.status(400).json({ error: 'Unlock number required for admin' });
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
      mobile: mobile || null,
      password_hash,
      role: finalRole,
      created_by: req.user._id,
      unlock_number: unlock_number || null,
      status: 'active'
    });

    res.status(201).json({
      message: 'User created successfully',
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

// Update user
router.put('/:id', auth, async (req, res) => {
  try {
    const user = await User.findById(req.params.id);
    
    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    // Check permissions
    if (req.user._id.toString() !== user._id.toString() && req.user.role === 'user') {
      return res.status(403).json({ error: 'Access denied' });
    }

    const { name, password, unlock_number, status } = req.body;
    
    if (name) user.name = name;
    if (password) user.password_hash = await bcrypt.hash(password, 10);
    
    // Check if unlock_number is being changed and if it already exists
    if (unlock_number !== undefined && unlock_number !== user.unlock_number) {
      if (unlock_number !== null) {
        const existingUserWithUnlock = await User.findOne({ unlock_number });
        if (existingUserWithUnlock) {
          return res.status(400).json({ error: 'This unlock number is already in use' });
        }
      }
      user.unlock_number = unlock_number;
    }
    
    if (status && (req.user.role === 'admin' || req.user.role === 'master_admin')) {
      user.status = status;
    }

    await user.save();

    res.json({ message: 'User updated successfully', user });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Get users by admin ID with pagination (master admin only)
router.get('/by-admin/:admin_id', auth, authorize('master_admin'), async (req, res) => {
  try {
    const { admin_id } = req.params;
    const { page = 1, limit = 20 } = req.query;

    const pageNum = parseInt(page);
    const limitNum = parseInt(limit);
    const skip = (pageNum - 1) * limitNum;

    const query = { created_by: admin_id, role: 'user' };
    
    const totalCount = await User.countDocuments(query);

    const users = await User.find(query)
      .select('-password_hash')
      .sort({ created_at: -1 })
      .skip(skip)
      .limit(limitNum);

    // Get admin info
    const admin = await User.findById(admin_id).select('name role unlock_number');

    // Transform users to include 'id' instead of '_id'
    const transformedUsers = users.map(user => ({
      id: user._id.toString(),
      name: user.name,
      mobile: user.mobile,
      role: user.role,
      created_by: user.created_by,
      unlock_number: user.unlock_number,
      status: user.status,
      created_at: user.created_at
    }));

    const transformedAdmin = admin ? {
      id: admin._id.toString(),
      name: admin.name,
      mobile: admin.mobile,
      role: admin.role,
      unlock_number: admin.unlock_number
    } : null;

    const response = {
      admin: transformedAdmin,
      users: transformedUsers,
      pagination: {
        total: totalCount,
        page: pageNum,
        limit: limitNum,
        totalPages: Math.ceil(totalCount / limitNum)
      }
    };

    res.json(response);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Get user dashboard stats
router.get('/:id/dashboard', auth, async (req, res) => {
  try {
    const { id } = req.params;
    
    // Check permissions
    if (req.user._id.toString() !== id && req.user.role !== 'admin' && req.user.role !== 'master_admin') {
      return res.status(403).json({ error: 'Access denied' });
    }

    const today = new Date();
    today.setHours(0, 0, 0, 0);

    const submissions = await Submission.find({ user_id: id });
    const todaySubmissions = await Submission.find({
      user_id: id,
      created_at: { $gte: today }
    });

    const totalSpent = submissions.reduce((sum, sub) => sum + sub.amount, 0);
    const todaySpent = todaySubmissions.reduce((sum, sub) => sum + sub.amount, 0);

    res.json({
      total_submissions: submissions.length,
      today_submissions: todaySubmissions.length,
      total_spent: totalSpent,
      today_spent: todaySpent
    });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

module.exports = router;


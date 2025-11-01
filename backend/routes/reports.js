const express = require('express');
const Submission = require('../models/Submission');
const WinningNumbers = require('../models/WinningNumbers');
const AISuggestion = require('../models/AISuggestion');
const User = require('../models/User');
const { auth, authorize } = require('../middleware/auth');

const router = express.Router();

// Get daily revenue
router.get('/revenue', auth, authorize('admin', 'master_admin'), async (req, res) => {
  try {
    const { start_date, end_date } = req.query;

    let query = { status: 'paid' };

    if (start_date && end_date) {
      query.created_at = {
        $gte: new Date(start_date),
        $lte: new Date(end_date)
      };
    }

    if (req.user.role === 'admin') {
      // Only see revenue from users they created
      const adminUsers = await User.find({ created_by: req.user._id }).select('_id');
      query.user_id = { $in: adminUsers.map(u => u._id) };
    }

    const submissions = await Submission.find(query);
    const totalRevenue = submissions.reduce((sum, sub) => sum + sub.amount, 0);

    res.json({
      total_revenue: totalRevenue,
      total_submissions: submissions.length,
      date_range: { start_date, end_date }
    });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Get revenue by submission type
router.get('/revenue-by-type', auth, authorize('admin', 'master_admin'), async (req, res) => {
  try {
    const { start_date, end_date } = req.query;

    let query = { status: 'paid' };

    if (start_date && end_date) {
      query.created_at = {
        $gte: new Date(start_date),
        $lte: new Date(end_date)
      };
    }

    if (req.user.role === 'admin') {
      const adminUsers = await User.find({ created_by: req.user._id }).select('_id');
      query.user_id = { $in: adminUsers.map(u => u._id) };
    }

    const submissions = await Submission.find(query);
    
    const revenueByType = submissions.reduce((acc, sub) => {
      acc[sub.submission_type] = (acc[sub.submission_type] || 0) + sub.amount;
      return acc;
    }, {});

    res.json(revenueByType);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Get top performing users
router.get('/top-users', auth, authorize('admin', 'master_admin'), async (req, res) => {
  try {
    const { limit = 10 } = req.query;

    let matchFilter = {};
    if (req.user.role === 'admin') {
      const adminUsers = await User.find({ created_by: req.user._id }).select('_id');
      matchFilter = { user_id: { $in: adminUsers.map(u => u._id) } };
    }

    const submissions = await Submission.aggregate([
      { $match: { ...matchFilter, status: 'paid' } },
      {
        $group: {
          _id: '$user_id',
          total_submissions: { $sum: 1 },
          total_spent: { $sum: '$amount' }
        }
      },
      { $sort: { total_submissions: -1 } },
      { $limit: parseInt(limit) }
    ]);

    const userIds = submissions.map(s => s._id);
    const users = await User.find({ _id: { $in: userIds } }).select('_id name email');

    const result = submissions.map(sub => {
      const user = users.find(u => u._id.toString() === sub._id.toString());
      return {
        ...sub,
        user: user || { _id: sub._id, name: 'Unknown', email: 'unknown@email.com' }
      };
    });

    res.json(result);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Get most repeated numbers
router.get('/top-numbers', auth, authorize('admin', 'master_admin'), async (req, res) => {
  try {
    const { limit = 10 } = req.query;

    let query = { status: 'paid' };
    if (req.user.role === 'admin') {
      const adminUsers = await User.find({ created_by: req.user._id }).select('_id');
      query.user_id = { $in: adminUsers.map(u => u._id) };
    }

    const topNumbers = await Submission.aggregate([
      { $match: query },
      {
        $group: {
          _id: '$number',
          count: { $sum: 1 }
        }
      },
      { $sort: { count: -1 } },
      { $limit: parseInt(limit) }
    ]);

    res.json(topNumbers);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Get AI suggestion accuracy
router.get('/ai-accuracy', auth, authorize('admin', 'master_admin'), async (req, res) => {
  try {
    const { date } = req.query;
    const targetDate = date || new Date().toISOString().split('T')[0];

    const winners = await WinningNumbers.findOne({ date: targetDate });
    if (!winners) {
      return res.status(404).json({ error: 'No winners for this date' });
    }

    const winningNumbers = winners.numbers.map(w => w.number);

    let matchFilter = {};
    if (req.user.role === 'admin') {
      const adminUsers = await User.find({ created_by: req.user._id }).select('_id');
      matchFilter = { user_id: { $in: adminUsers.map(u => u._id) } };
    }

    const suggestions = await AISuggestion.find({ ...matchFilter, date: targetDate });

    const accuracy = suggestions.map(sug => {
      const matches = sug.suggested_numbers.filter(num => winningNumbers.includes(num));
      return {
        user_id: sug.user_id,
        suggested_numbers: sug.suggested_numbers,
        matches: matches.length,
        matched_numbers: matches,
        mode: sug.mode
      };
    });

    res.json({
      date: targetDate,
      total_suggestions: accuracy.length,
      total_matches: accuracy.reduce((sum, a) => sum + a.matches, 0),
      accuracy_details: accuracy
    });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Overall analytics
router.get('/overview', auth, authorize('master_admin'), async (req, res) => {
  try {
    const totalUsers = await User.countDocuments({ role: 'user' });
    const totalAdmins = await User.countDocuments({ role: 'admin' });
    const totalSubmissions = await Submission.countDocuments();
    const totalWinners = await WinningNumbers.countDocuments();

    const submissions = await Submission.find({ status: 'paid' });
    const totalRevenue = submissions.reduce((sum, sub) => sum + sub.amount, 0);

    res.json({
      users: totalUsers,
      admins: totalAdmins,
      submissions: totalSubmissions,
      total_revenue: totalRevenue,
      winners_published: totalWinners
    });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

module.exports = router;


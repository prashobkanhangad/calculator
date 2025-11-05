const express = require('express');
const Submission = require('../models/Submission');
const AISuggestion = require('../models/AISuggestion');
const { auth } = require('../middleware/auth');

const router = express.Router();

// Create submission
router.post('/', auth, async (req, res) => {
  try {
    const { number, submission_type, count } = req.body;
    const user = req.user;

    if (!number || !/^\d{3}$/.test(number)) {
      return res.status(400).json({ error: 'Invalid 3-digit number' });
    }

    // Validate count
    const submissionCount = count || 1;
   if (submissionCount < 1) {
      return res.status(400).json({ error: 'Count must be at least 1' });
    }

    // Get admin who created this user (or use self for now)
    const admin_id = user.created_by || user._id;

    // Calculate total amount based on count
    const totalAmount = submissionCount * 10;

    // Use current UTC date to ensure consistent date regardless of server timezone
    // This prevents submissions from appearing as previous day due to timezone conversion
    const now = new Date();
    const created_at = new Date(now.toISOString());

    const submission = await Submission.create({
      user_id: user._id,
      admin_id: admin_id,
      number,
      count: submissionCount,
      amount: totalAmount,
      submission_type: submission_type || 'manual',
      status: 'paid',
      created_at: created_at
    });

    res.status(201).json({ 
      message: 'Submission successful', 
      submission: {
        id: submission._id.toString(),
        number: submission.number,
        count: submission.count,
        amount: submission.amount,
        submission_type: submission.submission_type,
        status: submission.status,
        created_at: submission.created_at
      }
    });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Get submissions (filtered by user)
router.get('/', auth, async (req, res) => {
  try {
    const { user_id, date, start_date, end_date, submission_type, page = 1, limit = 50 } = req.query;

    let query = {};

    if (req.user.role === 'user') {
      query.user_id = req.user._id;
    } else if (req.user.role === 'admin') {
      // Admin sees their created users
      const User = require('../models/User');
      const adminUsers = await User.find({ created_by: req.user._id.toString() }).select('_id');
      
      query.user_id = { $in: adminUsers.map(u => u._id) };
      
      // If specific user_id is provided for admin, filter by that user only
      if (user_id) {
        const isUserManaged = adminUsers.some(u => u._id.toString() === user_id);
        if (isUserManaged) {
          query.user_id = user_id;
        } else {
          return res.status(403).json({ error: 'Access denied to this user' });
        }
      }
    } else if (req.user.role === 'master_admin') {
      // Master admin can see all submissions (no user_id filter unless specified)
      if (user_id) {
        query.user_id = user_id;
      }
      // Otherwise, no filter means see all
    }

    // Date range filtering (start_date and end_date)
    if (start_date && end_date) {
      const startDateTime = new Date(start_date + 'T00:00:00.000Z');
      const endDateTime = new Date(end_date + 'T23:59:59.999Z');
      
      query.created_at = { $gte: startDateTime, $lte: endDateTime };
    } 
    // Single date filtering (backwards compatibility)
    else if (date) {
      const targetDate = new Date(date + 'T00:00:00.000Z');
      const startDate = new Date(targetDate);
      startDate.setUTCHours(0, 0, 0, 0);
      const endDate = new Date(targetDate);
      endDate.setUTCHours(23, 59, 59, 999);
      
      query.created_at = { $gte: startDate, $lte: endDate };
    }

    if (submission_type) {
      query.submission_type = submission_type;
    }
    
    // Pagination
    const pageNum = parseInt(page);
    const limitNum = parseInt(limit);
    const skip = (pageNum - 1) * limitNum;
    
    const submissions = await Submission.find(query)
      .populate('user_id', 'name mobile')
      .sort({ created_at: -1 })
      .skip(skip)
      .limit(limitNum);

    res.json(submissions);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Get single submission
router.get('/:id', auth, async (req, res) => {
  try {
    const submission = await Submission.findById(req.params.id);

    if (!submission) {
      return res.status(404).json({ error: 'Submission not found' });
    }

    // Check permissions
    if (req.user.role === 'user' && submission.user_id.toString() !== req.user._id.toString()) {
      return res.status(403).json({ error: 'Access denied' });
    }

    res.json(submission);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Get user's submission history
router.get('/user/:user_id/history', auth, async (req, res) => {
  try {
    const { user_id } = req.params;

    // Check permissions
    if (req.user.role === 'user' && req.user._id.toString() !== user_id) {
      return res.status(403).json({ error: 'Access denied' });
    }

    const submissions = await Submission.find({ user_id })
      .sort({ created_at: -1 });

    res.json(submissions);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

module.exports = router;


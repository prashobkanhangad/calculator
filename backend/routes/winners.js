const express = require('express');
const WinningNumbers = require('../models/WinningNumbers');
const Submission = require('../models/Submission');
const { auth, authorize } = require('../middleware/auth');

const router = express.Router();

// Publish winning numbers (admin and master admin)
router.post('/', auth, authorize('admin', 'master_admin'), async (req, res) => {
  try {
    const { date, numbers } = req.body;

    if (!numbers || !Array.isArray(numbers) || numbers.length < 1) {
      return res.status(400).json({ error: 'Invalid winning numbers' });
    }

    const targetDate = date || new Date().toISOString().split('T')[0];

    // Check if already exists
    const existing = await WinningNumbers.findOne({ date: targetDate });
    if (existing) {
      return res.status(400).json({ error: 'Winning numbers already published for this date' });
    }

    const winningNumbers = await WinningNumbers.create({
      date: targetDate,
      published_by_admin: req.user._id,
      numbers: numbers.map((num, index) => ({
        rank: index + 1,
        number: String(num).padStart(3, '0')
      }))
    });

    res.status(201).json({ message: 'Winning numbers published', winningNumbers });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Get winning numbers
router.get('/', auth, async (req, res) => {
  try {
    const { date, page = 1, limit = 20 } = req.query;

    let query = {};
    
    // Filter by admin - each admin sees only their own winning numbers
    if (req.user.role === 'admin') {
      query.published_by_admin = req.user._id;
    }
    // Master admin can see all winning numbers
    
    if (date) {
      query.date = date;
    }

    const pageNum = parseInt(page);
    const limitNum = parseInt(limit);
    const skip = (pageNum - 1) * limitNum;

    const totalCount = await WinningNumbers.countDocuments(query);
    const winners = await WinningNumbers.find(query)
      .sort({ date: -1 })
      .skip(skip)
      .limit(limitNum);

    res.json({
      winners,
      pagination: {
        currentPage: pageNum,
        totalPages: Math.ceil(totalCount / limitNum),
        totalCount,
        limit: limitNum,
        hasMore: skip + winners.length < totalCount
      }
    });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Get today's winning numbers
router.get('/today', async (req, res) => {
  try {
    const today = new Date().toISOString().split('T')[0];
    const winners = await WinningNumbers.findOne({ date: today });

    if (!winners) {
      return res.status(404).json({ error: 'No winners published for today' });
    }

    res.json(winners);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Update winning numbers (admin and master admin)
router.put('/:id', auth, authorize('admin', 'master_admin'), async (req, res) => {
  try {
    const { numbers } = req.body;

    if (!numbers || !Array.isArray(numbers) || numbers.length < 1) {
      return res.status(400).json({ error: 'Invalid winning numbers' });
    }

    const winningNumbers = await WinningNumbers.findById(req.params.id);

    if (!winningNumbers) {
      return res.status(404).json({ error: 'Winning numbers not found' });
    }

    // Check if admin is trying to edit their own winning numbers
    if (req.user.role === 'admin' && winningNumbers.published_by_admin.toString() !== req.user._id.toString()) {
      return res.status(403).json({ error: 'Access denied. You can only edit your own winning numbers' });
    }

    // Update the numbers
    winningNumbers.numbers = numbers.map((num, index) => ({
      rank: index + 1,
      number: String(num).padStart(3, '0')
    }));

    await winningNumbers.save();

    res.json({ message: 'Winning numbers updated successfully', winningNumbers });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Delete winning numbers (admin and master admin)
router.delete('/:id', auth, authorize('admin', 'master_admin'), async (req, res) => {
  try {
    const winningNumbers = await WinningNumbers.findById(req.params.id);

    if (!winningNumbers) {
      return res.status(404).json({ error: 'Winning numbers not found' });
    }

    // Check if admin is trying to delete their own winning numbers
    if (req.user.role === 'admin' && winningNumbers.published_by_admin.toString() !== req.user._id.toString()) {
      return res.status(403).json({ error: 'Access denied. You can only delete your own winning numbers' });
    }

    await WinningNumbers.findByIdAndDelete(req.params.id);

    res.json({ message: 'Winning numbers deleted successfully' });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Override winning numbers (master admin only)
router.put('/:id/override', auth, authorize('master_admin'), async (req, res) => {
  try {
    const { numbers, reason } = req.body;

    const winningNumbers = await WinningNumbers.findById(req.params.id);

    if (!winningNumbers) {
      return res.status(404).json({ error: 'Winning numbers not found' });
    }

    if (numbers) {
      winningNumbers.numbers = numbers.map((num, index) => ({
        rank: index + 1,
        number: String(num).padStart(3, '0')
      }));
    }

    winningNumbers.overridden_by_master_admin = req.user._id;
    winningNumbers.override_reason = reason;

    await winningNumbers.save();

    res.json({ message: 'Winning numbers overridden', winningNumbers });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Check user's matching submissions
router.get('/check-matches', auth, async (req, res) => {
  try {
    const { user_id, date } = req.query;
    const targetUserId = user_id || req.user._id;
    const targetDate = date || new Date().toISOString().split('T')[0];

    // Check permissions
    if (req.user.role === 'user' && req.user._id.toString() !== targetUserId.toString()) {
      return res.status(403).json({ error: 'Access denied' });
    }

    const winners = await WinningNumbers.findOne({ date: targetDate });
    if (!winners) {
      return res.status(404).json({ error: 'No winners for this date' });
    }

    const winningNumbersList = winners.numbers.map(w => w.number);

    const userSubmissions = await Submission.find({
      user_id: targetUserId,
      created_at: {
        $gte: new Date(targetDate),
        $lt: new Date(new Date(targetDate).setDate(new Date(targetDate).getDate() + 1))
      }
    });

    const matches = userSubmissions.filter(sub => 
      winningNumbersList.includes(sub.number)
    );

    res.json({
      total_submissions: userSubmissions.length,
      matches: matches.length,
      matched_submissions: matches,
      winning_numbers: winners.numbers
    });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

module.exports = router;


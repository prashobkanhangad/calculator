const express = require('express');
const AISuggestion = require('../models/AISuggestion');
const Submission = require('../models/Submission');
const WinningNumbers = require('../models/WinningNumbers');
const User = require('../models/User');
const { auth, authorize } = require('../middleware/auth');

const router = express.Router();

// Get AI suggestions for a user
router.get('/suggestions', auth, async (req, res) => {
  try {
    const { user_id, date } = req.query;
    const targetUserId = user_id || req.user._id;
    const targetDate = date || new Date().toISOString().split('T')[0];

    // Check permissions
    if (req.user.role === 'user' && req.user._id.toString() !== targetUserId.toString()) {
      return res.status(403).json({ error: 'Access denied' });
    }

    const suggestion = await AISuggestion.findOne({
      user_id: targetUserId,
      date: targetDate
    });

    if (!suggestion) {
      return res.status(404).json({ error: 'No suggestions found for this date' });
    }

    res.json(suggestion);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Generate AI suggestions
router.post('/generate', auth, authorize('admin', 'master_admin'), async (req, res) => {
  try {
    const { user_id, mode, date } = req.body;
    const targetDate = date || new Date().toISOString().split('T')[0];
    const targetMode = mode || 'random';

    // If specific user_id, generate for that user
    if (user_id) {
      const suggestion = await generateSuggestions(user_id, targetMode, targetDate);
      return res.json({ message: 'Suggestions generated', suggestion });
    }

    // Generate for all users
    let query = { status: 'active' };
    if (req.user.role === 'admin') {
      const adminUsers = await User.find({ created_by: req.user._id }).select('_id');
      query = { _id: { $in: adminUsers.map(u => u._id) }, status: 'active' };
    }

    const users = await User.find(query);
    const suggestions = [];

    for (const user of users) {
      try {
        const suggestion = await generateSuggestions(user._id, targetMode, targetDate);
        suggestions.push(suggestion);
      } catch (error) {
        console.error(`Error generating for user ${user._id}:`, error);
      }
    }

    res.json({ message: 'Suggestions generated', count: suggestions.length, suggestions });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Configure AI settings (Master Admin only)
router.put('/config', auth, authorize('master_admin'), async (req, res) => {
  try {
    const { mode } = req.body;

    if (!['random', 'pattern', 'hybrid', 'user_preference'].includes(mode)) {
      return res.status(400).json({ error: 'Invalid mode' });
    }

    // Store in a config document or return config
    res.json({ 
      message: 'AI config updated', 
      mode,
      config: { 
        mode,
        description: getModeDescription(mode)
      }
    });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Helper function to generate suggestions
async function generateSuggestions(user_id, mode, date) {
  // Check if already exists
  const existing = await AISuggestion.findOne({ user_id, date });
  if (existing) {
    await AISuggestion.deleteOne({ _id: existing._id });
  }

  let numbers = [];

  switch (mode) {
    case 'random':
      numbers = generateRandom(5);
      break;
    
    case 'pattern':
      numbers = await generatePattern(5);
      break;
    
    case 'hybrid':
      const randomNums = generateRandom(3);
      const patternNums = await generatePattern(2);
      numbers = [...randomNums, ...patternNums];
      break;
    
    case 'user_preference':
      numbers = await generateUserPreference(user_id, 5);
      break;
    
    default:
      numbers = generateRandom(5);
  }

  // Ensure no duplicates
  numbers = [...new Set(numbers)].slice(0, 5);

  // Pad to ensure 3 digits
  numbers = numbers.map(n => String(n).padStart(3, '0'));

  const suggestion = await AISuggestion.create({
    user_id,
    suggested_numbers: numbers,
    mode,
    date
  });

  return suggestion;
}

// Helper functions
function generateRandom(count) {
  return Array.from({ length: count }, () => 
    Math.floor(Math.random() * 1000)
  );
}

async function generatePattern(count) {
  // Get last 7 days of winning numbers
  const last7Winners = await WinningNumbers.find({})
    .sort({ date: -1 })
    .limit(7);

  if (last7Winners.length === 0) {
    return generateRandom(count);
  }

  // Extract all winning numbers
  const allNumbers = last7Winners.flatMap(w => w.numbers.map(n => n.number));
  
  // Pick random from these
  const weighted = [];
  for (let i = 0; i < count; i++) {
    const randomPick = allNumbers[Math.floor(Math.random() * allNumbers.length)];
    // Slight variation
    const num = parseInt(randomPick);
    const variation = Math.floor(Math.random() * 11) - 5;
    weighted.push(Math.max(0, Math.min(999, num + variation)));
  }

  return weighted;
}

async function generateUserPreference(user_id, count) {
  // Get user's past submissions
  const userSubmissions = await Submission.find({ user_id })
    .sort({ created_at: -1 })
    .limit(50);

  if (userSubmissions.length === 0) {
    return generateRandom(count);
  }

  const numbers = userSubmissions.map(s => parseInt(s.number));
  
  // Mix with slight variations
  const preferred = [];
  for (let i = 0; i < count; i++) {
    const baseNum = numbers[Math.floor(Math.random() * numbers.length)];
    const variation = Math.floor(Math.random() * 21) - 10;
    preferred.push(Math.max(0, Math.min(999, baseNum + variation)));
  }

  return preferred;
}

function getModeDescription(mode) {
  const descriptions = {
    random: 'Purely random 3-digit numbers',
    pattern: 'Numbers based on recent winning patterns',
    hybrid: 'Mix of random and pattern-based numbers',
    user_preference: 'Numbers based on user submission history'
  };
  return descriptions[mode] || descriptions.random;
}

module.exports = router;


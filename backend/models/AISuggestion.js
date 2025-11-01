const mongoose = require('mongoose');

const aiSuggestionSchema = new mongoose.Schema({
  user_id: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    required: true
  },
  suggested_numbers: {
    type: [String],
    required: true,
    validate: {
      validator: function(arr) {
        return arr.length === 5 && arr.every(num => /^\d{3}$/.test(num));
      },
      message: 'Must have exactly 5 three-digit numbers'
    }
  },
  mode: {
    type: String,
    enum: ['random', 'pattern', 'hybrid', 'user_preference'],
    default: 'random'
  },
  date: {
    type: String,
    required: true,
    index: true
  },
  created_at: {
    type: Date,
    default: Date.now
  }
});

aiSuggestionSchema.index({ user_id: 1, date: 1 });

module.exports = mongoose.model('AISuggestion', aiSuggestionSchema);


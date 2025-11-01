const mongoose = require('mongoose');

const winningNumberSchema = new mongoose.Schema({
  date: {
    type: String,
    required: true,
    unique: true,
    index: true
  },
  published_by_admin: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    required: true
  },
  numbers: {
    type: [{
      rank: {
        type: Number,
        required: true,
        min: 1
      },
      number: {
        type: String,
        required: true,
        validate: {
          validator: function(v) {
            return /^\d{3}$/.test(v);
          },
          message: 'Number must be exactly 3 digits'
        }
      }
    }],
    required: true,
    validate: {
      validator: function(arr) {
        return arr.length >= 1;
      },
      message: 'Must have at least 1 winning number'
    }
  },
  overridden_by_master_admin: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    default: null
  },
  override_reason: {
    type: String,
    default: null
  },
  created_at: {
    type: Date,
    default: Date.now
  }
});

module.exports = mongoose.model('WinningNumbers', winningNumberSchema);


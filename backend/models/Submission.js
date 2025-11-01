const mongoose = require('mongoose');

const submissionSchema = new mongoose.Schema({
  user_id: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    required: true
  },
  admin_id: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    required: true
  },
  number: {
    type: String,
    required: true,
    validate: {
      validator: function(v) {
        return /^\d{3}$/.test(v);
      },
      message: 'Number must be exactly 3 digits'
    },

  },
  count: {
    type: Number,
    required: true,
    default: 1,
    min: 1,
    max: 100
  },
  amount: {
    type: Number,
    default: 10
  },
  submission_type: {
    type: String,
    enum: ['manual', 'auto', 'single', 'multiple'],
    default: 'manual'
  },
  status: {
    type: String,
    enum: ['paid', 'pending', 'failed'],
    default: 'paid'
  },
  created_at: {
    type: Date,
    default: Date.now
  }
});

submissionSchema.index({ user_id: 1, created_at: -1 });
submissionSchema.index({ admin_id: 1, created_at: -1 });
submissionSchema.index({ number: 1 });

module.exports = mongoose.model('Submission', submissionSchema);


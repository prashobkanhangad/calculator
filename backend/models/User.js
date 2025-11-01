const mongoose = require('mongoose');

const userSchema = new mongoose.Schema({
  name: {
    type: String,
    required: true
  },
  mobile: {
    type: String,
    default: null
  },
  password_hash: {
    type: String,
    required: true
  },
  role: {
    type: String,
    enum: ['user', 'admin', 'master_admin'],
    default: 'user'
  },
  created_by: {
    type: mongoose.Schema.Types.ObjectId,
    ref: 'User',
    default: null
  },
  unlock_number: {
    type: Number,
    default: null  // If null, uses global/master admin unlock number
  },
  status: {
    type: String,
    enum: ['active', 'suspended'],
    default: 'active'
  },
  created_at: {
    type: Date,
    default: Date.now
  }
});

userSchema.index({ role: 1 });
userSchema.index({ created_by: 1 });
userSchema.index({ unlock_number: 1 }, { unique: true, sparse: true }); // sparse allows null values

module.exports = mongoose.model('User', userSchema);


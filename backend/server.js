const express = require('express');
const mongoose = require('mongoose');
const cors = require('cors');
const dotenv = require('dotenv');

dotenv.config();

const app = express();

// Middleware
app.use(cors());
app.use(express.json());
app.use(express.urlencoded({ extended: true }));


// Additional health check at root
app.get('/health', (req, res) => {
  res.json({ status: 'ok', message: 'Health check endpoint' });
});



// Database connection - modern mongoose (v8+) doesn't need those options
mongoose.connect(process.env.MONGODB_URI)
  .then(() => {
    console.log('✅ MongoDB connected');
    // Create default master admin if not exists
    createDefaultMasterAdmin();
  })
  .catch((err) => {
    console.error('❌ MongoDB connection error:', err.message);
    console.log('⚠️  Server will start but database operations will fail');
    console.log('💡 Tip: Update MongoDB Atlas IP whitelist at: https://cloud.mongodb.com/');
  });

const createDefaultMasterAdmin = async () => {
  const bcrypt = require('bcryptjs');
  const User = require('./models/User');
  
  const masterAdmin = await User.findOne({ role: 'master_admin' });
  if (!masterAdmin) {
    const hashedPassword = await bcrypt.hash('admin123', 10);
    await User.create({
      name: 'Master Admin',
      email: 'master@admin.com',
      password_hash: hashedPassword,
      role: 'master_admin',
      status: 'active',
      unlock_number: 100  // Default unlock number
    });
    console.log('✅ Default Master Admin created (email: master@admin.com, password: admin123)');
  }
};

// API Routes
app.use('/api/auth', require('./routes/auth'));
app.use('/api/users', require('./routes/users'));
app.use('/api/submissions', require('./routes/submissions'));
app.use('/api/ai', require('./routes/ai'));
app.use('/api/winners', require('./routes/winners'));
app.use('/api/reports', require('./routes/reports'));

const PORT = process.env.PORT || 5001;
app.listen(PORT, () => {
  console.log('\n🚀 =================');
  console.log(`🚀 Server running on http://localhost:${PORT}`);
  console.log(`🚀 Environment: ${process.env.NODE_ENV || 'development'}`);
  console.log('🚀 Test: http://localhost:5001/api/health');
  console.log('🚀 =================\n');
});

module.exports = app;


const express = require('express');
const cors = require('cors');
const mongoose = require('mongoose');
require('dotenv').config();

const authenticateToken = require('./middleware/auth');
const User = require('./models/User');
const Request = require('./models/Request');

const app = express();
app.use(cors());
app.use(express.json());

// health check
app.get('/health', (req, res) => {
  res.json({ status: 'ok', service: 'helphub-api' });
});

// -------- Users --------
// Sync / create user profile from Firebase token
app.post('/me/sync', authenticateToken, async (req, res) => {
  try {
    const { uid, email, name } = req.user;
    const update = { email: email || null, name: name || 'Unnamed' };
    const user = await User.findOneAndUpdate(
      { firebaseUid: uid },
      { $setOnInsert: { firebaseUid: uid, createdAt: new Date() }, $set: update },
      { upsert: true, new: true }
    );
    res.json(user);
  } catch (err) {
    res.status(400).json({ error: err.message });
  }
});

// -------- Requests --------
// Create request (must be logged in)
app.post('/requests', authenticateToken, async (req, res) => {
  try {
    const r = new Request({
      ...req.body,
      ownerUid: req.user.uid
    });
    await r.save();
    res.status(201).json(r);
  } catch (err) {
    res.status(400).json({ error: err.message });
  }
});

// Get all requests (public)
app.get('/requests', async (req, res) => {
  const list = await Request.find().sort({ createdAt: -1 });
  res.json(list);
});

// Accept request (must be logged in, not owner)
app.post('/requests/:id/accept', authenticateToken, async (req, res) => {
  try {
    const r = await Request.findById(req.params.id);
    if (!r) return res.status(404).json({ error: 'Not found' });
    if (r.status !== 'open') return res.status(400).json({ error: 'Not open' });
    if (r.ownerUid === req.user.uid) return res.status(400).json({ error: 'Owner cannot accept' });

    r.status = 'accepted';
    r.acceptedByUid = req.user.uid;
    r.acceptedAt = new Date();
    await r.save();

    res.json(r);
  } catch (err) {
    res.status(400).json({ error: err.message });
  }
});

// Complete request (must be owner)
app.post('/requests/:id/complete', authenticateToken, async (req, res) => {
  try {
    const r = await Request.findById(req.params.id);
    if (!r) return res.status(404).json({ error: 'Not found' });
    if (r.ownerUid !== req.user.uid) return res.status(403).json({ error: 'Only owner can complete' });
    if (r.status !== 'accepted') return res.status(400).json({ error: 'Request not in accepted state' });

    r.status = 'completed';
    await r.save();
    res.json(r);
  } catch (err) {
    res.status(400).json({ error: err.message });
  }
});

const PORT = process.env.PORT || 5050;

mongoose.connect(process.env.MONGO_URI)
  .then(() => {
    console.log('MongoDB connected');
    app.listen(PORT, () => {
      console.log(`API listening on http://localhost:${PORT}`);
    });
  })
  .catch(err => {
    console.error('MongoDB error:', err);
    process.exit(1);
  });

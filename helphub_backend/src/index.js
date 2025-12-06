// helphub_backend/src/index.js
const express = require('express');
const cors = require('cors');
const mongoose = require('mongoose');
require('dotenv').config();

const authenticateToken = require('./middleware/auth');
const User = require('./models/User');
const Request = require('./models/Request');
const Message = require('./models/Message');

const app = express();
app.use(cors());
app.use(express.json());

// ---------- Health ----------
app.get('/health', (req, res) => {
  res.json({ status: 'ok', service: 'helphub-api' });
});

// ---------- Users ----------
app.post(['/me/sync', '/api/me/sync'], authenticateToken, async (req, res) => {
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
    console.error('POST /api/me/sync error:', err);
    res.status(400).json({ error: err.message });
  }
});

// ---------- Requests ----------

// Create request
app.post(['/requests', '/api/requests'], authenticateToken, async (req, res) => {
  try {
    const r = new Request({
      ...req.body,
      ownerUid: req.user.uid,
    });
    await r.save();
    res.status(201).json(r);
  } catch (err) {
    console.error('POST /api/requests error:', err);
    res.status(400).json({ error: err.message });
  }
});

// Get requests
app.get(['/requests', '/api/requests'], async (req, res) => {
  try {
    const { owner, status, includeCompleted } = req.query;
    const filter = {};

    if (owner) {
      filter.ownerUid = owner;
      if (status) filter.status = status;
    } else {
      if (status) {
        filter.status = status;
      } else if (!includeCompleted) {
        filter.status = { $ne: 'complete' };
      }
    }

    const list = await Request.find(filter).sort({ createdAt: -1 }).lean();
    res.json(list);
  } catch (err) {
    console.error('GET /api/requests error:', err);
    res.status(500).json({ error: 'Failed to fetch requests' });
  }
});

// ---------- Helper acceptance system ----------

// Helper requests to help on a request
app.post(
  ['/requests/:id/request-help', '/api/requests/:id/request-help'],
  authenticateToken,
  async (req, res) => {
    try {
      const userUid = req.user.uid;
      const r = await Request.findById(req.params.id);
      if (!r) return res.status(404).json({ error: 'Request not found' });

      if (r.ownerUid === userUid) {
        return res
          .status(400)
          .json({ error: 'Owner cannot request to help own request' });
      }
      if (r.status === 'complete') {
        return res
          .status(400)
          .json({ error: 'Request is already complete' });
      }
      if (r.acceptedByUid && r.acceptedByUid !== userUid) {
        return res
          .status(400)
          .json({ error: 'Request already has a helper' });
      }

      if (!Array.isArray(r.pendingHelpers)) {
        r.pendingHelpers = [];
      }
      if (r.pendingHelpers.includes(userUid)) {
        // already pending; no change needed
        return res.json({ ok: true, alreadyPending: true, request: r });
      }

      r.pendingHelpers.push(userUid);
      await r.save();
      res.json({ ok: true, request: r });
    } catch (err) {
      console.error('POST /api/requests/:id/request-help error:', err);
      res.status(400).json({ error: err.message });
    }
  }
);

// Owner views pending helpers (returns uid + name + email)
app.get(
  ['/requests/:id/pending-helpers', '/api/requests/:id/pending-helpers'],
  authenticateToken,
  async (req, res) => {
    try {
      const userUid = req.user.uid;
      const r = await Request.findById(req.params.id);
      if (!r) return res.status(404).json({ error: 'Request not found' });

      if (r.ownerUid !== userUid) {
        return res
          .status(403)
          .json({ error: 'Only the owner can view pending helpers' });
      }

      const pending = r.pendingHelpers || [];

      // Look up users for those UIDs
      const users = await User.find({
        firebaseUid: { $in: pending },
      }).lean();

      const byUid = new Map(users.map((u) => [u.firebaseUid, u]));

      const detailed = pending.map((uid) => {
        const u = byUid.get(uid);
        return {
          uid,
          name: u?.name || '(No name)',
          email: u?.email || null,
        };
      });

      res.json({ pendingHelpers: detailed });
    } catch (err) {
      console.error('GET /api/requests/:id/pending-helpers error:', err);
      res.status(400).json({ error: err.message });
    }
  }
);

// Owner approves a helper
app.post(
  ['/requests/:id/approve-helper', '/api/requests/:id/approve-helper'],
  authenticateToken,
  async (req, res) => {
    try {
      const userUid = req.user.uid;
      const { helperUid } = req.body;

      if (!helperUid) {
        return res.status(400).json({ error: 'helperUid is required' });
      }

      const r = await Request.findById(req.params.id);
      if (!r) return res.status(404).json({ error: 'Request not found' });

      if (r.ownerUid !== userUid) {
        return res
          .status(403)
          .json({ error: 'Only the owner can approve a helper' });
      }
      if (r.status === 'complete') {
        return res
          .status(400)
          .json({ error: 'Cannot approve helper for completed request' });
      }

      if (!Array.isArray(r.pendingHelpers) || !r.pendingHelpers.includes(helperUid)) {
        return res
          .status(400)
          .json({ error: 'This user is not in pending helpers' });
      }

      r.acceptedByUid = helperUid;
      r.acceptedAt = new Date();
      r.status = 'in_progress';
      // clear pending list (single-helper model)
      r.pendingHelpers = [];
      await r.save();

      res.json(r);
    } catch (err) {
      console.error('POST /api/requests/:id/approve-helper error:', err);
      res.status(400).json({ error: err.message });
    }
  }
);

// ---------- Existing accept / status / complete ----------

// Legacy: helper directly accepts request (bypassing pending list)
app.post(
  ['/requests/:id/accept', '/api/requests/:id/accept'],
  authenticateToken,
  async (req, res) => {
    try {
      const r = await Request.findById(req.params.id);
      if (!r) return res.status(404).json({ error: 'Not found' });
      if (r.ownerUid === req.user.uid) {
        return res.status(400).json({ error: 'Owner cannot accept' });
      }
      if (r.status !== 'active') {
        return res.status(400).json({ error: 'Not active' });
      }

      r.status = 'in_progress';
      r.acceptedByUid = req.user.uid;
      r.acceptedAt = new Date();
      await r.save();

      res.json(r);
    } catch (err) {
      console.error('POST /api/requests/:id/accept error:', err);
      res.status(400).json({ error: err.message });
    }
  }
);

// Owner updates status
app.patch(
  ['/requests/:id/status', '/api/requests/:id/status'],
  authenticateToken,
  async (req, res) => {
    try {
      const { status } = req.body;
      const allowedValues = ['active', 'in_progress', 'complete'];
      if (!allowedValues.includes(status)) {
        return res.status(400).json({ error: 'INVALID_STATUS' });
      }

      const r = await Request.findById(req.params.id);
      if (!r) return res.status(404).json({ error: 'Not found' });
      if (r.ownerUid !== req.user.uid) {
        return res
          .status(403)
          .json({ error: 'Only owner can change status' });
      }

      const from = r.status;
      const to = status;

      const allowed = new Set([
        'active->in_progress',
        'in_progress->complete',
        'active->complete',
      ]);

      if (from === to || !allowed.has(`${from}->${to}`)) {
        return res
          .status(400)
          .json({ error: 'INVALID_TRANSITION', from, to });
      }

      if (from === 'in_progress' && to === 'active') {
        r.acceptedByUid = null;
        r.acceptedAt = null;
      }

      r.status = to;
      await r.save();
      res.json(r);
    } catch (err) {
      console.error('PATCH /api/requests/:id/status error:', err);
      res.status(400).json({ error: err.message });
    }
  }
);

// Legacy complete route
app.post(
  ['/requests/:id/complete', '/api/requests/:id/complete'],
  authenticateToken,
  async (req, res) => {
    try {
      const r = await Request.findById(req.params.id);
      if (!r) return res.status(404).json({ error: 'Not found' });
      if (r.ownerUid !== req.user.uid) {
        return res
          .status(403)
          .json({ error: 'Only owner can complete' });
      }
      if (r.status !== 'in_progress' && r.status !== 'active') {
        return res
          .status(400)
          .json({ error: 'Request not in a completable state' });
      }

      r.status = 'complete';
      await r.save();
      res.json(r);
    } catch (err) {
      console.error('POST /api/requests/:id/complete error:', err);
      res.status(400).json({ error: err.message });
    }
  }
);

// ---------- Messaging ----------

// Get all messages for a request
app.get(
  ['/requests/:id/messages', '/api/requests/:id/messages'],
  authenticateToken,
  async (req, res) => {
    try {
      const requestId = req.params.id;
      const userUid = req.user.uid;

      const r = await Request.findById(requestId);
      if (!r) return res.status(404).json({ error: 'Request not found' });

      const isOwner = r.ownerUid === userUid;
      const isHelper = r.acceptedByUid === userUid;

      if (!isOwner && !isHelper) {
        return res
          .status(403)
          .json({ error: 'Not a participant in this request' });
      }

      const msgs = await Message.find({ requestId })
        .sort({ createdAt: 1 })
        .lean();

      res.json(msgs);
    } catch (err) {
      console.error('GET /api/requests/:id/messages error:', err);
      res.status(500).json({ error: 'Failed to fetch messages' });
    }
  }
);

// Send a message
app.post(
  ['/requests/:id/messages', '/api/requests/:id/messages'],
  authenticateToken,
  async (req, res) => {
    try {
      const requestId = req.params.id;
      const body = req.body.body;
      const fromUid = req.user.uid;

      if (!body || body.trim() === '') {
        return res
          .status(400)
          .json({ error: 'Message body is required' });
      }

      const r = await Request.findById(requestId);
      if (!r) return res.status(404).json({ error: 'Request not found' });

      const isOwner = r.ownerUid === fromUid;
      const isHelper = r.acceptedByUid === fromUid;

      if (!isOwner && !isHelper) {
        return res
          .status(403)
          .json({ error: 'Not a participant in this request' });
      }

      const toUid = isOwner ? r.acceptedByUid : r.ownerUid;

      if (!toUid) {
        return res.status(400).json({
          error: 'Cannot send message: request has no helper yet',
        });
      }

      const msg = new Message({
        requestId,
        fromUid,
        toUid,
        body,
      });

      await msg.save();
      res.json(msg);
    } catch (err) {
      console.error('POST /api/requests/:id/messages error:', err);
      res.status(500).json({ error: 'Failed to send message' });
    }
  }
);

// ---------- My Chats (requests I'm participating in) ----------
app.get(
  ['/my-chats', '/api/my-chats'],
  authenticateToken,
  async (req, res) => {
    try {
      const uid = req.user.uid;

      const chats = await Request.find({
        acceptedByUid: { $ne: null }, // only requests with an accepted helper
        $or: [
          { ownerUid: uid },          // I'm the owner
          { acceptedByUid: uid },     // I'm the helper
        ],
      })
        .sort({ updatedAt: -1 })
        .lean();

      console.log('GET /api/my-chats uid=', uid, 'chats count=', chats.length);
      res.json(chats);
    } catch (err) {
      console.error('GET /api/my-chats error:', err);
      res.status(500).json({ error: 'Failed to load chats' });
    }
  }
);

// ---------- Server ----------
const PORT = process.env.PORT || 5050;

mongoose
  .connect(process.env.MONGO_URI)
  .then(() => {
    console.log('MongoDB connected');
    app.listen(PORT, () => {
      console.log(`API listening on http://localhost:${PORT}`);
    });
  })
  .catch((err) => {
    console.error('MongoDB error:', err);
    process.exit(1);
  });

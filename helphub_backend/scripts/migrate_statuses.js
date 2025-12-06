// scripts/migrate_statuses.js
require('dotenv').config();
const mongoose = require('mongoose');
const Request = require('../src/models/Request'); // adjust path if your models live elsewhere

(async () => {
  try {
    await mongoose.connect(process.env.MONGO_URI);
    console.log('Connected');

    const ops = [
      { filter: { status: 'open' }, update: { $set: { status: 'active' } } },
      { filter: { status: 'accepted' }, update: { $set: { status: 'in_progress' } } },
      { filter: { status: 'completed' }, update: { $set: { status: 'complete' } } },
      { filter: { $or: [{ status: { $exists: false } }, { status: '' }, { status: null }] }, update: { $set: { status: 'active' } } },
    ];

    for (const { filter, update } of ops) {
      const res = await Request.updateMany(filter, update);
      console.log(`Updated ${res.modifiedCount} docs for`, filter);
    }

    console.log('Done');
    await mongoose.disconnect();
  } catch (e) {
    console.error(e);
    process.exit(1);
  }
})();

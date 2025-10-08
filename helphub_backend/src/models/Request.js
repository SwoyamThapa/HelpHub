const mongoose = require('mongoose');

const requestSchema = new mongoose.Schema({
  ownerUid:     { type: String, required: true }, // Firebase UID
  title:        { type: String, required: true },
  description:  { type: String, required: true },
  category:     { type: String },
  reward:       { type: Number },
  status:       { type: String, enum: ['open','accepted','completed','cancelled'], default: 'open' },
  acceptedByUid:{ type: String }, // Firebase UID
  createdAt:    { type: Date, default: Date.now },
  acceptedAt:   { type: Date }
});

module.exports = mongoose.model('Request', requestSchema);

const mongoose = require('mongoose');

const RequestSchema = new mongoose.Schema(
  {
    ownerUid: { type: String, required: true, index: true },
    title: { type: String, required: true, trim: true },
    description: { type: String, required: true, trim: true },
    category: { type: String, default: null },
    reward: { type: Number, default: null },

    status: {
      type: String,
      enum: ['active', 'in_progress', 'complete'],
      default: 'active',
      index: true,
    },

    pendingHelpers: {
      type: [String],        
      default: [],
    },

    acceptedByUid: { type: String, default: null },
    acceptedAt: { type: Date, default: null },
  },
  {
    timestamps: true,
  }
);

RequestSchema.index({ status: 1, createdAt: -1 });
RequestSchema.index({ ownerUid: 1, createdAt: -1 });

module.exports = mongoose.model('Request', RequestSchema);

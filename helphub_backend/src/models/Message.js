const mongoose = require('mongoose');

const MessageSchema = new mongoose.Schema(
  {
    requestId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Request',
      required: true,
      index: true,
    },
    fromUid: {
      type: String,
      required: true,
      index: true,
    },
    toUid: {
      type: String,
      required: true,
      index: true,
    },
    body: {
      type: String,
      required: true,
      trim: true,
    },
  },
  {
    timestamps: true,
  }
);

MessageSchema.index({ requestId: 1, createdAt: 1 });
MessageSchema.index({ toUid: 1, createdAt: -1 });

module.exports = mongoose.model('Message', MessageSchema);

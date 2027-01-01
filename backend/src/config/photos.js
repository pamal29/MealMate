const multer = require('multer');
const { createClient } = require('@supabase/supabase-js');

// Every photo in the app is kept in this public Supabase storage bucket.
const BUCKET = 'avatars';
const EXT = { 'image/jpeg': '.jpg', 'image/png': '.png', 'image/webp': '.webp' };

// Created on first use, so the API still starts without Supabase settings.
let storageClient;
function bucket() {
  storageClient ??= createClient(process.env.SUPABASE_URL, process.env.SUPABASE_SERVICE_ROLE_KEY);
  return storageClient.storage.from(BUCKET);
}

const photosConfigured = () =>
  Boolean(process.env.SUPABASE_URL && process.env.SUPABASE_SERVICE_ROLE_KEY);

/** Middleware that reads one image from the form field into req.file. */
function readPhoto(field, maxMb) {
  const upload = multer({
    storage: multer.memoryStorage(),
    limits: { fileSize: maxMb * 1024 * 1024 },
    fileFilter: (req, file, cb) =>
      EXT[file.mimetype] ? cb(null, true) : cb(new Error('INVALID_IMAGE')),
  }).single(field);

  return (req, res, next) => upload(req, res, (err) => {
    if (!err) return next();
    if (err.code === 'LIMIT_FILE_SIZE') {
      return res.status(400).json({ message: `Image must be ${maxMb}MB or smaller` });
    }
    if (err.message === 'INVALID_IMAGE') {
      return res.status(400).json({ message: 'Only JPG, PNG or WebP images are allowed' });
    }
    console.error(err);
    res.status(400).json({ message: 'Upload failed' });
  });
}

/** Stores the image in a folder and returns its public address. */
async function storePhoto(folder, file) {
  const path = `${folder}/${Date.now()}${EXT[file.mimetype]}`;
  const { error } = await bucket().upload(path, file.buffer, { contentType: file.mimetype });
  if (error) throw error;
  return bucket().getPublicUrl(path).data.publicUrl;
}

/** Deletes a stored photo. A leftover file does no harm, so failures are only logged. */
async function removePhoto(url) {
  const path = url?.split(`/${BUCKET}/`)[1];
  if (!path) return;
  try {
    const { error } = await bucket().remove([path]);
    if (error) throw error;
  } catch (err) {
    console.error('Photo was not deleted:', err.message);
  }
}

module.exports = { photosConfigured, readPhoto, storePhoto, removePhoto };

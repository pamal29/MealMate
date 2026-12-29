/**
 * Last middleware in the app: turns anything a route throws into a JSON reply.
 * Express passes errors from async routes here without a try/catch.
 */
// Express recognises an error handler by its four parameters.
function errorHandler(err, req, res, next) {
  if (res.headersSent) return next(err);

  if (err.type === 'entity.parse.failed') {
    return res.status(400).json({ message: 'Request body is not valid JSON' });
  }
  // Errors Express marks as safe to show, such as a body that is too large.
  if (err.expose && err.status >= 400 && err.status < 500) {
    return res.status(err.status).json({ message: err.message });
  }

  console.error(err);
  res.status(500).json({ message: 'Server error' });
}

module.exports = { errorHandler };

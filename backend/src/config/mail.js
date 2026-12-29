/**
 * Sends email through Brevo's HTTP API (https://developers.brevo.com).
 * Needs BREVO_API_KEY and MAIL_FROM, a sender address verified in Brevo.
 */
const mailConfigured = () => Boolean(process.env.BREVO_API_KEY && process.env.MAIL_FROM);

async function sendMail({ to, subject, text }) {
  const res = await fetch('https://api.brevo.com/v3/smtp/email', {
    method: 'POST',
    headers: { 'api-key': process.env.BREVO_API_KEY, 'Content-Type': 'application/json' },
    body: JSON.stringify({
      sender: { name: 'MealMate', email: process.env.MAIL_FROM },
      to: [{ email: to }],
      subject,
      textContent: text,
    }),
    signal: AbortSignal.timeout(15_000),
  });
  if (!res.ok) throw new Error(`Email was not sent: ${res.status} ${await res.text()}`);
}

module.exports = { mailConfigured, sendMail };

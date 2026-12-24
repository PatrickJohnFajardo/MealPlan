/**
 * Chomp - Gmail Invite Sender (Google Apps Script)
 *
 * Only signed-in Chomp admins can send: every request must carry a Firebase
 * ID token from a Google sign-in whose email is listed in ADMIN_EMAILS.
 *
 * Setup / update:
 * 1. Open the project at https://script.google.com with your admin Gmail.
 * 2. Replace all the code with this file and save.
 * 3. Existing deployment: "Deploy" -> "Manage deployments" -> edit (pencil)
 *    -> Version: "New version" -> "Deploy". This keeps the same URL.
 *    First time: "Deploy" -> "New deployment" -> "Web app",
 *    Execute as "Me", Who has access "Anyone".
 * 4. Authorize the permissions Google asks for.
 */

// Keep in sync with the admin list in lib/screens/chef_login_screen.dart.
var ADMIN_EMAILS = [
  'jherichorapizc.vipscaleph@gmail.com',
  'iru.xfnite@gmail.com',
];

// Firebase web API key (public by design; it only identifies the project).
var FIREBASE_API_KEY = 'AIzaSyAt-a_LQzljCYcnVaP7z7lu-hV_k1XgS5Q';

// Fixed here so a request cannot choose its own download link.
var APK_URL =
  'https://github.com/PatrickJohnFajardo/MealPlan/releases/download/apps/app-release.apk';

var ALLOWED_ROLES = ['Chef', 'Member'];
var MAX_INVITES_PER_DAY = 20;

function doPost(e) {
  try {
    var data = JSON.parse(e.postData.contents);

    var admin = _verifyAdmin(String(data.idToken || ''));
    if (!admin) {
      return _json({ ok: false, error: 'Not authorized' });
    }

    var toEmail = String(data.email || '').trim().toLowerCase();
    // Exactly one plain address: no commas, spaces or markup.
    if (toEmail.length > 254 ||
        !/^[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}$/.test(toEmail)) {
      return _json({ ok: false, error: 'Invalid email' });
    }

    var roleName = String(data.role || 'Member');
    if (ALLOWED_ROLES.indexOf(roleName) === -1) {
      return _json({ ok: false, error: 'Invalid role' });
    }

    if (!_takeDailySlot()) {
      return _json({ ok: false, error: 'Daily invite limit reached' });
    }

    var displayName = _cleanName(data.name, 'there');
    var adminName = _cleanName(admin.displayName, 'Chomp Admin');

    var subject = "You're invited to Chomp as a " + roleName + '!';
    var htmlBody =
      '<div style="font-family:Arial,sans-serif;max-width:520px;margin:0 auto;padding:24px;background:#181A33;color:#ffffff;border-radius:16px;">' +
      '<h2 style="margin:0 0 8px 0;color:#889BFF;">Welcome to Chomp!</h2>' +
      '<p style="color:#E2E5F5;line-height:1.5;">Hi <strong>' + _escape(displayName) + '</strong>,</p>' +
      '<p style="color:#E2E5F5;line-height:1.5;"><strong>' + _escape(adminName) + '</strong> invited you to join <strong>Chomp</strong> as a <strong>' + roleName + '</strong>.</p>' +
      '<div style="margin:24px 0;">' +
      '<a href="' + APK_URL + '" style="display:inline-block;background:#463FD6;color:#ffffff;text-decoration:none;font-weight:bold;padding:12px 22px;border-radius:10px;">Download Chomp App (APK)</a>' +
      '</div>' +
      '<p style="color:#B4BAE8;font-size:13px;line-height:1.5;">' +
      '1. Download and install the Chomp app using the button above.<br>' +
      '2. Open Chomp and tap <strong>Continue with Google</strong> using <strong>' + _escape(toEmail) + '</strong>.<br>' +
      '3. Your <strong>' + roleName + '</strong> account is already set up automatically!' +
      '</p>' +
      '</div>';

    var plainBody =
      'Hi ' + displayName + ',\n\n' +
      adminName + ' invited you to join Chomp as a ' + roleName + '!\n\n' +
      '1. Download & install the Chomp app:\n' + APK_URL + '\n\n' +
      '2. Open Chomp and sign in with Google using ' + toEmail + '.\n\n' +
      'See you in Chomp!';

    MailApp.sendEmail({
      to: toEmail,
      subject: subject,
      body: plainBody,
      htmlBody: htmlBody,
      name: 'Chomp Household',
    });

    return _json({ ok: true });
  } catch (err) {
    console.error(err);
    return _json({ ok: false, error: 'Request failed' });
  }
}

/**
 * Asks Firebase to validate the token. Returns the user only for a verified
 * Google account listed in ADMIN_EMAILS, otherwise null.
 */
function _verifyAdmin(idToken) {
  if (!idToken) return null;
  var resp = UrlFetchApp.fetch(
    'https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=' + FIREBASE_API_KEY,
    {
      method: 'post',
      contentType: 'application/json',
      payload: JSON.stringify({ idToken: idToken }),
      muteHttpExceptions: true,
    }
  );
  if (resp.getResponseCode() !== 200) return null;

  var user = (JSON.parse(resp.getContentText()).users || [])[0];
  if (!user || user.disabled || user.emailVerified !== true) return null;

  var usedGoogle = (user.providerUserInfo || []).some(function (p) {
    return p.providerId === 'google.com';
  });
  var email = String(user.email || '').toLowerCase();
  return usedGoogle && ADMIN_EMAILS.indexOf(email) !== -1 ? user : null;
}

/** Counts invites per day so a misused account cannot send in bulk. */
function _takeDailySlot() {
  var lock = LockService.getScriptLock();
  lock.waitLock(10000);
  try {
    var props = PropertiesService.getScriptProperties();
    var today = Utilities.formatDate(new Date(), 'UTC', 'yyyy-MM-dd');
    var saved = (props.getProperty('inviteCount') || '').split(':');
    var count = saved[0] === today ? Number(saved[1]) : 0;
    if (count >= MAX_INVITES_PER_DAY) return false;
    props.setProperty('inviteCount', today + ':' + (count + 1));
    return true;
  } finally {
    lock.releaseLock();
  }
}

/** Drops characters that could form links or markup in a name. */
function _cleanName(value, fallback) {
  var name = String(value || '')
    .replace(/[\u0000-\u001f<>\/\\:@."]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim()
    .slice(0, 40);
  return name || fallback;
}

function _escape(text) {
  return String(text)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

function _json(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj)).setMimeType(
    ContentService.MimeType.JSON
  );
}

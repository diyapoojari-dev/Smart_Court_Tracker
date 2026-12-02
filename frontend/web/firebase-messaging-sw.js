
/*
 * Smart Court Tracker
 * Firebase Cloud Messaging Web Service Worker
 *
 * Receives background hearing and case notifications.
 */

importScripts(
  'https://www.gstatic.com/firebasejs/10.13.2/firebase-app-compat.js'
);

importScripts(
  'https://www.gstatic.com/firebasejs/10.13.2/firebase-messaging-compat.js'
);

// Replace these values with your Firebase WEB app configuration.
// These are public Firebase app identifiers, not server secrets.
firebase.initializeApp({
  apiKey: 'AIzaSyCb74SkbkCoaJ0os3aoev3Va3E4Fh9xNZY',
  authDomain: 'smartcourttracker.firebaseapp.com',
  projectId: 'smartcourttracker',
  storageBucket: 'smartcourttracker.firebasestorage.app',
  messagingSenderId: '773862230183',
  appId: '1:773862230183:web:0cbd2e23d42942a672b382'
});

const messaging = firebase.messaging();

// Firebase automatically displays background notifications
// when the message contains a notification payload.
//
// For data-only messages, display a notification ourselves.
messaging.onBackgroundMessage((payload) => {
  console.log(
    '[Smart Court Tracker] Background message received',
    payload.messageId
  );

  if (payload.notification) {
    return;
  }

  const title = payload.data?.title || 'Smart Court Tracker';
  const body =
      payload.data?.body || 'You have a new court update.';

  self.registration.showNotification(title, {
    body: body,
    icon: '/icons/Icon-192.png',
    tag: payload.data?.notification_id || 'court-update',
    data: {
      url: '/'
    }
  });
});

// Open Smart Court Tracker when a notification is clicked.
self.addEventListener('notificationclick', (event) => {
  event.notification.close();

  const destination = new URL('/', self.location.origin).href;

  event.waitUntil(
    clients.matchAll({
      type: 'window',
      includeUncontrolled: true
    }).then((windows) => {
      for (const windowClient of windows) {
        if (windowClient.url.startsWith(self.location.origin)) {
          return windowClient.focus();
        }
      }

      return clients.openWindow(destination);
    })
  );
});

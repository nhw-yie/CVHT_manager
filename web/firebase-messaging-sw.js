// Firebase Messaging Service Worker
// This file handles FCM notifications when the app is closed on web

importScripts('https://www.gstatic.com/firebasejs/10.5.0/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.5.0/firebase-messaging-compat.js');

// Initialize Firebase
const firebaseConfig = {
  apiKey: 'AIzaSyDvJEXs42aiIy-sccwlovzuAsQ5fc2zND8',
  authDomain: 'cvht-p.firebaseapp.com',
  projectId: 'cvht-p',
  storageBucket: 'cvht-p.firebasestorage.app',
  messagingSenderId: '355665583076',
  appId: '1:355665583076:web:45e54e5b805ba7bf6e05f1'
};

firebase.initializeApp(firebaseConfig);
const messaging = firebase.messaging();

// Handle background messages (when app is closed)
messaging.onBackgroundMessage(function(payload) {
  console.log('🔔 Background Message received: ', payload);

  const notificationTitle = payload.notification?.title || payload.data?.title || 'Thông báo mới từ CVHT';
  const notificationBody = payload.notification?.body || payload.data?.body || 'Bạn có thông báo mới';
  const notificationOptions = {
    body: notificationBody,
    icon: '/icons/Icon-192.png',
    badge: '/icons/Icon-192.png',
    tag: 'cvht-notification',
    data: {
      click_action: '/',
      ...payload.data
    },
    actions: [
      {
        action: 'view',
        title: 'Xem ngay',
        icon: '/icons/Icon-192.png'
      }
    ],
    requireInteraction: true,
    vibrate: [200, 100, 200]
  };

  // Show notification
  return self.registration.showNotification(notificationTitle, notificationOptions);
});

// Handle notification click when app is closed
self.addEventListener('notificationclick', function(event) {
  console.log('🖱️ Notification click received: ', event);

  event.notification.close();

  // Handle action buttons
  if (event.action === 'view' || !event.action) {
    // Get the data from notification
    const data = event.notification.data || {};
    const type = data.type;
    const id = data.id;

    // Determine URL based on notification type
    let targetUrl = '/';
    
    if (type === 'activity') {
      targetUrl = `/student/activities`;
    } else if (type === 'meeting') {
      targetUrl = `/student/meetings`;
    } else if (type === 'notification') {
      targetUrl = `/student/notifications`;
    }

    // Open or focus the app
    event.waitUntil(
      clients.matchAll({
        type: 'window'
      }).then(function(clientList) {
        // If app is already open, focus it
        for (var i = 0; i < clientList.length; i++) {
          var client = clientList[i];
          if (client.url.includes(self.location.origin) && 'focus' in client) {
            client.focus();
            client.postMessage({
              type: 'NOTIFICATION_CLICK',
              data: data
            });
            return;
          }
        }
        
        // If app is not open, open it
        if (clients.openWindow) {
          return clients.openWindow(targetUrl);
        }
      })
    );
  }
});

// Handle push subscription change
self.addEventListener('pushsubscriptionchange', function(event) {
  console.log('🔄 Push subscription changed');
  // Handle subscription change if needed
});

console.log('🚀 Firebase Messaging Service Worker loaded');
// استيراد مكتبات فايربيس
importScripts("https://www.gstatic.com/firebasejs/9.22.0/firebase-app-compat.js");
importScripts("https://www.gstatic.com/firebasejs/9.22.0/firebase-messaging-compat.js");

// ✅ هنا يجب وضع بيانات "Config" وليس المفاتيح الطويلة
// تجد هذه البيانات في: Project Settings -> General -> Your apps -> Web App
firebase.initializeApp({
  apiKey: "AIzaSy........................", // 👈 تأكد أنه يبدأ بـ AIza
  authDomain: "isp-ticketing.firebaseapp.com",
  projectId: "isp-ticketing",
  storageBucket: "isp-ticketing.appspot.com",
  messagingSenderId: "123456789", // 👈 أرقام فقط
  appId: "1:123456789:web:xxxxxx"
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  console.log('[firebase-messaging-sw.js] Received background message ', payload);
  const notificationTitle = payload.notification.title;
  const notificationOptions = {
    body: payload.notification.body,
    icon: '/icons/Icon-192.png'
  };

  self.registration.showNotification(notificationTitle, notificationOptions);
});
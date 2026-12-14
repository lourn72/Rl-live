const CACHE = 'rl-live-v4';

self.addEventListener('notificationclick', event => {
  event.notification.close();

  event.waitUntil(
    clients.matchAll({
      type: 'window',
      includeUncontrolled: true
    }).then(async windowClients => {

      const target = new URL('./', self.registration.scope).href;

      for (const client of windowClients) {
        if (client.url.startsWith(self.registration.scope)) {
          await client.navigate(target);
          return client.focus();
        }
      }

      return clients.openWindow(target);
    })
  );
});

const CACHE = 'rl-live-v7';

self.addEventListener('install', event => {
  self.skipWaiting();
});

self.addEventListener('activate', event => {
  event.waitUntil(self.clients.claim());
});

self.addEventListener('push', event => {
  let data = {};
  try {
    data = event.data ? event.data.json() : {};
  } catch {
    data = { title: 'RL LIVE', body: event.data ? event.data.text() : 'Nouvelle notification' };
  }
  const teamImage = data.team_image || data.image_url || data.icon || './icon-192.png';
  event.waitUntil(self.registration.showNotification(data.title || 'RL LIVE', {
    body: data.body || 'Nouvelle information Rocket League',
    icon: teamImage,
    image: data.image || data.team_image || data.image_url || undefined,
    badge: './icon-192.png',
    tag: data.tag || 'rl-live',
    data: { url: data.url || './' }
  }));
});

self.addEventListener('notificationclick', event => {
  event.notification.close();
  event.waitUntil(clients.matchAll({ type: 'window', includeUncontrolled: true }).then(async windowClients => {
    const target = new URL('./', self.registration.scope).href;
    for (const client of windowClients) {
      if (client.url.startsWith(self.registration.scope)) {
        await client.navigate(target);
        return client.focus();
      }
    }
    return clients.openWindow(target);
  }));
});

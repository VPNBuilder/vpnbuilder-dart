// Example payloads copied from the App API spec (app-v2.yaml).

const tokenActiveUser = {
  'token': '18|Q2hhbmdlTWVJbkFSZWFsQXBwVG9rZW5FeGFtcGxlMDI',
  'user': activeUser,
};

const activeUser = {
  'id': 42,
  'name': 'Ada Lovelace',
  'email': 'ada@example.com',
  'created_at': '2026-11-02T09:14:05Z',
  'revenuecat_app_user_id': 'vb_42',
  'subscription': {
    'active': true,
    'type': '1 Year',
    'expires_at': '2027-11-02T09:14:05Z',
    'source': 'app_store',
    'manage_url': 'https://apps.apple.com/account/subscriptions',
  },
  'connection_limit': 5,
};

const tokenNewUser = {
  'token': '17|Q2hhbmdlTWVJbkFSZWFsQXBwVG9rZW5FeGFtcGxlMDE',
  'user': {
    'id': 43,
    'name': 'Ada Lovelace',
    'email': 'ada@example.com',
    'created_at': '2026-12-02T17:44:00Z',
    'revenuecat_app_user_id': 'vb_43',
    'subscription': {
      'active': false,
      'type': null,
      'expires_at': null,
      'source': null,
      'manage_url': null,
    },
    'connection_limit': 5,
  },
};

const deviceCode = {
  'device_code': '7fKq2ZbW9xLmN4pR8sTv1yC3dE5gH6jA0uBn2MkQwXzYcVrS',
  'user_code': 'HQ7M-2KXP',
  'verification_url': 'https://www.acmevpn.example/tv',
  'verification_url_complete': 'https://www.acmevpn.example/tv?code=HQ7M-2KXP',
  'expires_in': 600,
  'interval': 5,
};

const approvedDevice = {
  'device_name': 'Living room TV',
  'platform': 'androidtv'
};

const serversLegacy = {
  'servers': [
    {
      'id': 12,
      'country': {'code': 'DE', 'name': 'Germany'},
      'city': 'Frankfurt',
      'hostname': 'fra-01.vpn.acmevpn.example',
      'ip': '198.51.100.24',
      'latitude': 50.1109,
      'longitude': 8.6821,
      'load': 37,
    },
    {
      'id': 4,
      'country': {'code': 'GB', 'name': 'United Kingdom'},
      'city': 'London',
      'hostname': null,
      'ip': '198.51.100.7',
      'latitude': 51.5072,
      'longitude': -0.1276,
      'load': null,
    },
  ],
};

const serversBoth = {
  'servers': [
    {
      'id': 4,
      'country': {'code': 'GB', 'name': 'United Kingdom'},
      'city': 'London',
      'hostname': null,
      'ip': '198.51.100.7',
      'latitude': 51.5072,
      'longitude': -0.1276,
      'load': 52,
      'fleet': 'legacy',
    },
    {
      'id': 100003,
      'country': {'code': 'GB', 'name': 'United Kingdom'},
      'city': 'London',
      'hostname': 'lon-1.nodes.acmevpn.example',
      'ip': '203.0.113.20',
      'latitude': 51.5072,
      'longitude': -0.1276,
      'load': 8,
      'fleet': 'nodes',
      'protocols': ['openvpn-udp', 'openvpn-tcp', 'wireguard'],
    },
  ],
};

const legacyTemplate =
    'client\ndev tun\nnobind\npersist-key\npersist-tun\nremote-cert-tls server\n'
    'verb 3\n<ca>\n-----BEGIN CERTIFICATE-----\nMIIB...\n'
    '-----END CERTIFICATE-----\n</ca>\n';

const profileLegacy = {
  'profile': {
    'template': legacyTemplate,
    'transports': [
      {'id': 'udp', 'proto': 'udp', 'port': 1194},
      {'id': 'tcp', 'proto': 'tcp', 'port': 443},
    ],
    'credentials': {
      'username': 'acme7k2m9x4q1b8z',
      'password': 'Xq4v9TzL2mWp8RkN',
    },
  },
};

const profileWireGuardNode = {
  'profile': {
    'template': 'client\ndev tun\nnobind\nremote-cert-tls server\n'
        'data-ciphers AES-256-GCM:CHACHA20-POLY1305:AES-128-GCM\n'
        'redirect-gateway def1 ipv6\nexplicit-exit-notify 2\n<ca>\n'
        '-----BEGIN CERTIFICATE-----\nMIIB...\n-----END CERTIFICATE-----\n'
        '</ca>\n<tls-crypt>\n-----BEGIN OpenVPN Static key V1-----\n...\n'
        '-----END OpenVPN Static key V1-----\n</tls-crypt>\n',
    'transports': [
      {'id': 'udp', 'proto': 'udp', 'port': 1194},
      {'id': 'tcp', 'proto': 'tcp', 'port': 443},
      {'id': 'wireguard', 'proto': 'wireguard', 'port': 51820},
    ],
    'credentials': {
      'username': 'acme7k2m9x4q1b8z',
      'password': 'Xq4v9TzL2mWp8RkN',
    },
    'fleet': 'nodes',
    'wireguard': {
      'server_public_key': 'hP3mVx0bqT2Wd9sYk6nRfLz1cAe8uJ4gHo7iN5tBQkE=',
      'endpoint': '203.0.113.20:51820',
      'allowed_ips': '0.0.0.0/0, ::/0',
      'dns': ['10.100.0.1'],
      'address': '10.100.0.7/32',
      'address_v6': 'fd5b:8b:0:100::7/128',
      'persistent_keepalive': 25,
    },
  },
};

const wireguardAddresses = {
  'wireguard': {
    'address': '10.100.0.7/32',
    'address_v6': 'fd5b:8b:0:100::7/128',
    'dns': ['10.100.0.1'],
  },
};

const ovpnFile =
    'client\ndev tun\nnobind\npersist-key\npersist-tun\nremote-cert-tls server\n'
    'verb 3\n<ca>\n-----BEGIN CERTIFICATE-----\nMIIB...\n'
    '-----END CERTIFICATE-----\n</ca>\nremote fra-01.vpn.acmevpn.example 1194\n'
    'proto udp\nauth-user-pass\n';

const manualCredentials = {
  'credentials': [
    {
      'id': 311,
      'label': 'Home router',
      'username': 'acmeq8w3e5r7t9y2',
      'created_at': '2026-10-11T18:20:00Z',
      'last_used_at': '2026-12-01T07:02:41Z',
    },
  ],
};

const manualCredentialCreated = {
  'credential': {
    'id': 312,
    'label': 'Home router',
    'username': 'acmez4x6c8v1b3n5',
    'created_at': '2026-12-02T17:44:00Z',
    'last_used_at': null,
    'password': 'Pm7rWq2xKt9vLz4N',
  },
};

const devices = {
  'devices': [
    {
      'id': 301,
      'name': "Ada's iPhone",
      'platform': 'ios',
      'created_at': '2026-11-02T09:15:12Z',
      'last_seen_at': '2026-12-02T17:40:03Z',
      'current': true,
    },
    {
      'id': 305,
      'name': 'Living room TV',
      'platform': 'android',
      'created_at': '2026-11-20T20:01:44Z',
      'last_seen_at': null,
      'current': false,
    },
  ],
};

const sessions = {
  'limit': 5,
  'enforced': true,
  'sessions': [
    {
      'server': {'id': 12, 'city': 'Frankfurt', 'country_code': 'DE'},
      'started_at': '2026-12-02T16:58:10Z',
      'device': {'id': 301, 'name': "Ada's iPhone"},
      'kind': 'device',
    },
    {
      'server': {'id': 100003, 'city': 'London', 'country_code': 'GB'},
      'started_at': '2026-12-02T17:20:44Z',
      'device': {'id': null, 'name': 'Home router'},
      'kind': 'manual',
    },
  ],
};

const appConfig = {
  'latest_version': '2.5.0',
  'min_supported_version': '2.0.0',
  'update_url': 'https://apps.apple.com/app/id0000000000',
  'links': {
    'website': 'https://www.acmevpn.example',
    'pricing': 'https://www.acmevpn.example/pricing',
    'account': 'https://www.acmevpn.example/account',
    'help': 'https://help.acmevpn.example',
    'privacy': 'https://www.acmevpn.example/privacy',
    'terms': 'https://www.acmevpn.example/terms',
    'support_email': 'support@acmevpn.example',
  },
  'announcement': {
    'id': 'winter-2026',
    'title': 'New servers in Tokyo',
    'body': 'Three new locations are live.',
    'url': 'https://www.acmevpn.example/blog/tokyo',
  },
  'connection_limit': 5,
};

const ip = {'ip': '203.0.113.20'};

const supportReference = {'reference': 'MV-7KQ2D'};

const supportTickets = {
  'tickets': [
    {
      'reference': 'MV-7KQ2D',
      'subject': "Can't connect on hotel Wi-Fi",
      'category': 'technical',
      'status': 'waiting',
      'source': 'app',
      'created_at': '2026-12-02T08:03:11Z',
      'last_message_at': '2026-12-02T10:15:40Z',
      'unread': true,
      'preview': 'Thanks for the logs. Please try the TCP transport in '
          'Settings and let us know.',
    },
  ],
  'unread_count': 1,
};

const supportTicket = {
  'ticket': {
    'reference': 'MV-7KQ2D',
    'subject': "Can't connect on hotel Wi-Fi",
    'category': 'technical',
    'status': 'waiting',
    'source': 'app',
    'created_at': '2026-12-02T08:03:11Z',
    'last_message_at': '2026-12-02T10:15:40Z',
    'has_logs': true,
    'messages': [
      {
        'id': 0,
        'from': 'customer',
        'author_name': null,
        'body': "Can't connect on hotel Wi-Fi since this morning.",
        'created_at': '2026-12-02T08:03:11Z',
        'attachments': [
          {
            'id': 41,
            'filename': 'screenshot.png',
            'mime': 'image/png',
            'size': 182044,
          },
        ],
      },
      {
        'id': 97,
        'from': 'staff',
        'author_name': 'Grace',
        'body': 'Thanks for the logs. Please try the TCP transport in '
            'Settings and let us know.',
        'created_at': '2026-12-02T10:15:40Z',
        'attachments': <Object>[],
      },
    ],
  },
};

Map<String, Object?> error(String code, String message,
        [Map<String, List<String>>? fields]) =>
    {
      'error': {
        'code': code,
        'message': message,
        if (fields != null) 'fields': fields,
      },
    };

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:repas_courses/services/sync_address.dart';

InternetAddress v4(String ip) => InternetAddress(ip);

void main() {
  test('préfère le Wi-Fi au câble', () {
    final InternetAddress? picked = pickSyncAddress(<SyncInterface>[
      SyncInterface('Ethernet 2', <InternetAddress>[v4('192.168.1.168')]),
      SyncInterface('Wi-Fi', <InternetAddress>[v4('192.168.1.50')]),
    ]);
    expect(picked?.address, '192.168.1.50');
  });

  test('ignore les interfaces virtuelles et les VPN', () {
    final InternetAddress? picked = pickSyncAddress(<SyncInterface>[
      SyncInterface('wt0', <InternetAddress>[v4('100.126.193.57')]),
      SyncInterface('Tailscale', <InternetAddress>[v4('100.101.1.2')]),
      SyncInterface('vEthernet (WSL)', <InternetAddress>[v4('172.20.0.1')]),
      SyncInterface('Wi-Fi 2', <InternetAddress>[v4('169.254.10.2')]),
      SyncInterface('Ethernet 2', <InternetAddress>[v4('192.168.1.168')]),
    ]);
    expect(picked?.address, '192.168.1.168');
  });

  test('refuse une adresse de VPN même sur un nom ordinaire', () {
    final InternetAddress? picked = pickSyncAddress(<SyncInterface>[
      SyncInterface('Ethernet 3', <InternetAddress>[v4('100.64.0.10')]),
    ]);
    expect(picked, isNull);
  });

  test('sans réseau physique, aucune adresse', () {
    expect(pickSyncAddress(const <SyncInterface>[]), isNull);
    expect(
      pickSyncAddress(<SyncInterface>[
        SyncInterface('lo', <InternetAddress>[v4('127.0.0.1')]),
        SyncInterface('docker0', <InternetAddress>[v4('172.17.0.1')]),
      ]),
      isNull,
    );
  });

  test('accepte une interface au nom inconnu comme dernier choix', () {
    final InternetAddress? picked = pickSyncAddress(<SyncInterface>[
      SyncInterface('reseau0', <InternetAddress>[v4('10.0.0.8')]),
    ]);
    expect(picked?.address, '10.0.0.8');
  });
}

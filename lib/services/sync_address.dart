import 'dart:io';

/// Une interface réseau telle que vue par le système : un nom et ses adresses.
class SyncInterface {
  const SyncInterface(this.name, this.addresses);

  final String name;
  final List<InternetAddress> addresses;
}

/// Noms d'interfaces virtuelles : VPN, machines virtuelles, conteneurs,
/// ponts. Elles ne servent pas à la synchronisation et ne sont pas exposées.
final RegExp _virtualName = RegExp(
  r'veethernet|vmware|vmnet|virtualbox|vbox|hyper-v|wsl|docker|^br-|^virbr|'
  r'^veth|^tun|^tap|^wg\d|^wt\d|^utun|^awdl|^llw|^bridge|^p2p|^rmnet|'
  r'^pdp_ip|^ppp\d|^ipsec|^gif\d|^stf\d|^zt|^ham\d|tailscale|zerotier|'
  r'wireguard|nordlynx|mullvad|proton|warp|openvpn|anyconnect|globalprotect|'
  r'cisco|loopback|^lo\d*$|bluetooth|^bt\d',
  caseSensitive: false,
);

/// Noms habituels du Wi-Fi et du câble selon les systèmes.
final RegExp _wifiName = RegExp(
  r'wi-fi|wifi|wlan|wlp|wlx|wireless|sans fil|^en\d',
  caseSensitive: false,
);
final RegExp _wiredName = RegExp(
  r'ethernet|^eth\d|^enp|^ens|^eno|local area|câble',
  caseSensitive: false,
);

/// Vrai seulement pour une adresse privée (RFC 1918), celle d'un réseau local
/// de maison : 10.0.0.0/8, 172.16.0.0/12 ou 192.168.0.0/16.
///
/// Tout le reste est refusé : adresses publiques, lien local (169.254.x),
/// NAT opérateur et VPN (100.64.0.0/10), multicast, boucle locale.
bool _usable(InternetAddress address) {
  if (address.type != InternetAddressType.IPv4 || address.isLoopback) {
    return false;
  }
  final List<int> bytes = address.rawAddress;
  if (bytes.length != 4) {
    return false;
  }
  if (bytes[0] == 10) {
    return true; // 10.0.0.0/8
  }
  if (bytes[0] == 172 && bytes[1] >= 16 && bytes[1] <= 31) {
    return true; // 172.16.0.0/12
  }
  if (bytes[0] == 192 && bytes[1] == 168) {
    return true; // 192.168.0.0/16
  }
  return false;
}

/// Choisit l'adresse locale de la réception : le Wi-Fi d'abord, puis le câble,
/// puis la première interface physique trouvée. Renvoie `null` si aucune
/// interface physique n'a d'adresse utilisable.
InternetAddress? pickSyncAddress(Iterable<SyncInterface> interfaces) {
  InternetAddress? best;
  int bestRank = 3;
  for (final SyncInterface interface in interfaces) {
    final String name = interface.name;
    if (_virtualName.hasMatch(name)) {
      continue;
    }
    final int rank = _wifiName.hasMatch(name)
        ? 0
        : (_wiredName.hasMatch(name) ? 1 : 2);
    if (rank >= bestRank) {
      continue;
    }
    for (final InternetAddress address in interface.addresses) {
      if (_usable(address)) {
        best = address;
        bestRank = rank;
        break;
      }
    }
  }
  return best;
}

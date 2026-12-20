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

/// Vrai pour une adresse IPv4 joignable sur le réseau local de la maison.
bool _usable(InternetAddress address) {
  if (address.type != InternetAddressType.IPv4 ||
      address.isLoopback ||
      address.isMulticast) {
    return false;
  }
  final List<int> bytes = address.rawAddress;
  if (bytes.length != 4) {
    return false;
  }
  // 0.0.0.0/8 (inutilisable), 224.0.0.0/4 et plus (multicast, réservé).
  if (bytes[0] == 0 || bytes[0] >= 224) {
    return false;
  }
  // 169.254.0.0/16 : adresse automatique sans routeur.
  if (bytes[0] == 169 && bytes[1] == 254) {
    return false;
  }
  // 100.64.0.0/10 : NAT opérateur et VPN (Tailscale, WARP...).
  if (bytes[0] == 100 && bytes[1] >= 64 && bytes[1] <= 127) {
    return false;
  }
  return true;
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

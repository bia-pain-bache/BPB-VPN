import '../../../models/settings.dart' show ExitNode;
import '../context.dart';
import '../geo_assets.dart';
import '../routing.dart';
import 'constants.dart';

/// The routing rules, in the order Xray applies them.
List<Rule> buildRoutingRules(
  XrayContext ctx, {
  required List<GeoAsset> geo,
  required bool isBalancer,
  required bool isServerlessPacket,
  required bool isServerlessDns,
  required bool isWarp,
  required String dnsOutbound,
}) {
  final routing = ctx.profile.routing;
  final rules = <Rule>[
    Rule(inboundTag: ['tun', 'mixed-in'], port: 53, outboundTag: dnsOutbound),
  ];

  final outTag = isBalancer ? 'all-proxies' : 'proxy';

  // Through the connection itself: the remote DNS over VLESS / WARP (also with a Psiphon / Tor
  // exit, like BPB with a chain proxy, since the connection is up first), and Psiphon / Tor
  // reaching their servers as an exit (Serverless: with fragment).
  if (!ctx.frontedExit && !isServerlessDns) {
    rules.add(
      Rule(
        inboundTag: [if (ctx.hasExit) ctx.exitInbound, 'remote-dns'],
        outboundTag: isBalancer ? null : outTag,
        balancerTag: isBalancer ? outTag : null,
      ),
    );
  }

  if (isServerlessDns) {
    for (final name in fakeSniServers.keys) {
      rules.add(
        Rule(inboundTag: ['$name-dns'], outboundTag: 'tls-wrapper-$name'),
      );
    }
  }
  // Domain Fronting with an exit: no DNS module tag (its local DNS is localhost, not routed).
  if (!ctx.frontedExit) {
    rules.add(Rule(inboundTag: ['dns'], outboundTag: 'direct'));
  }
  // BitTorrent direct, matched by Xray's sniffers (TCP and uTP, whatever destOverride is), and
  // before the UDP block so its UDP (uTP, DHT) goes direct too.
  if (routing.bypass.isOn('bittorrent')) {
    rules.add(Rule(protocol: ['bittorrent'], outboundTag: 'direct'));
  }

  final blockDomains = [
    ...geo.where((g) => g.isBlock).map((g) => g.geosite),
    ...routing.block.domains.map((d) => 'domain:$d'),
  ];
  if (blockDomains.isNotEmpty) {
    rules.add(Rule(domain: blockDomains, outboundTag: 'block'));
  }

  final bypassDomains = [
    'geosite:private',
    ...geo
        .where((g) => !g.isBlock && g.dns != GeoDns.antiSanction)
        .map((g) => g.geosite),
    ...routing.bypass.domains.map((d) => 'domain:$d'),
    if (ctx.antiSanction)
      ...geo.where((g) => g.dns == GeoDns.antiSanction).map((g) => g.geosite),
    if (ctx.antiSanction)
      ...routing.sanctionBypass.domains.map((d) => 'domain:$d'),
  ];
  rules.add(Rule(domain: bypassDomains, outboundTag: 'direct'));

  final blockIps = [
    '10.10.34.34/24',
    '2001:4188:2:600:10:10:34:34/112',
    ...geo.where((g) => g.isBlock && g.geoip != null).map((g) => g.geoip!),
    ...routing.block.ips,
  ];
  rules.add(Rule(ip: blockIps, outboundTag: 'block'));

  final bypassIps = [
    'geoip:private',
    ...geo.where((g) => !g.isBlock && g.geoip != null).map((g) => g.geoip!),
    ...routing.bypass.ips,
  ];
  rules.add(Rule(ip: bypassIps, outboundTag: 'direct'));

  // The worker and Tor only carry TCP (the worker also DNS); refuse other UDP so apps fall
  // back to TCP fast. Psiphon carries UDP (over its udpgw), and the chain proxy is the exit
  // for everything, UDP included.
  final tcpOnly =
      ctx.exit == ExitNode.tor ||
      (!isServerlessPacket &&
          !isServerlessDns &&
          !isWarp &&
          ctx.exit != ExitNode.psiphon &&
          ctx.exit != ExitNode.chain);
  if (tcpOnly) {
    rules.add(Rule(network: 'udp', outboundTag: 'block'));
  } else if (routing.block.isOn('quic')) {
    rules.add(Rule(port: 443, network: 'udp', outboundTag: 'block'));
  }

  final domainStrategy = routing.domainStrategy.xray;
  final network = tcpOnly ? 'tcp' : 'tcp,udp';
  final outbound = ctx.hasExit ? 'exit' : outTag;
  final balanced = isBalancer && !ctx.hasExit;

  rules.add(
    Rule(
      ip: domainStrategy == 'AsIs' ? null : ['0.0.0.0/0', '::/0'],
      network: domainStrategy == 'AsIs' ? network : null,
      outboundTag: balanced ? null : outbound,
      balancerTag: balanced ? outbound : null,
    ),
  );

  return rules;
}

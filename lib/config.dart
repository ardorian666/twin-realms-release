import 'dart:convert';
import 'dart:io';
import 'l10n.dart';

typedef Json = Map<String, dynamic>;
List<String> csv(String s) => s.split(RegExp(r'[,\n]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
class WgProfile {
  final String id, name, text;
  WgProfile(this.id, this.name, this.text);
  Json toJson() => {'id':id,'name':name,'text':text};
  factory WgProfile.fromJson(Json j) => WgProfile(j['id'],j['name'],j['text']);
  static void key(String? value, String field) {
    try { if (base64Decode(value ?? '').length == 32) return; } catch (_) {}
    throw FormatException(tr('Некорректный $field (ожидается ключ WireGuard 32 байта)','Invalid $field (expected 32-byte WireGuard key)'));
  }
  static void cidr(String s) {
    final p=s.split('/'); final ip=InternetAddress.tryParse(p.first);
    final bits=p.length==2?int.tryParse(p.last):null;
    if(ip==null || bits==null || bits<0 || bits>(ip.type==InternetAddressType.IPv4?32:128)) throw FormatException(tr('Некорректный CIDR: ожидается IP-адрес с префиксом, например 10.0.0.2/32.','Invalid CIDR: expected IP address with prefix, e.g. 10.0.0.2/32.'));
  }
  // An imported DNS IP is usable only if the endpoint has a source address of
  // that family and a peer route covers it. This cannot prove server reachability.
  String? routedDns({bool ipv4Only=false}) {
    final ep=endpoint();
    final families=(ep['address'] as List).map((a)=>InternetAddress.tryParse((a as String).split('/').first)?.type).toSet();
    final ranges=(ep['peers'] as List).expand((peer)=>(peer['allowed_ips'] as List).cast<String>());
    final m=RegExp(r'^\s*DNS\s*=\s*([^#\r\n]+)',multiLine:true,caseSensitive:false).firstMatch(text);
    for(final value in csv(m?.group(1)??'')) {
      final ip=InternetAddress.tryParse(value);
      if(ip==null||!families.contains(ip.type)||(ipv4Only&&ip.type!=InternetAddressType.IPv4)) continue;
      for(final range in ranges) {
        final parts=range.split('/'); final network=InternetAddress.tryParse(parts.first);
        if(network==null||network.type!=ip.type) continue;
        final bits=int.parse(parts.last); final a=ip.rawAddress,b=network.rawAddress;
        var matches=true;
        for(var bit=0;bit<bits;bit++) {final mask=1<<(7-bit%8); if((a[bit~/8]&mask)!=(b[bit~/8]&mask)){matches=false;break;}}
        if(matches)return value;
      }
    }
    return null;
  }
  Json endpoint({String? detour}) {
    final iface=<String,String>{}; final peers=<Map<String,String>>[];
    Map<String,String>? section;
    int lineNumber=0;
    for (final raw in const LineSplitter().convert(text.replaceFirst('\uFEFF',''))) {
      lineNumber++;
      final line=raw.split('#').first.trim(); if(line.isEmpty||line.startsWith(';')) continue;
      if(line.toLowerCase()=='[interface]') { if(section!=null) throw FormatException(tr('Повторный Interface','Duplicate Interface')); section=iface; continue; }
      if(line.toLowerCase()=='[peer]') { if(section==null) throw FormatException(tr('Сначала Interface','Interface must come first')); section=<String,String>{}; peers.add(section); continue; }
      final eq=line.indexOf('='); if(eq<1 || section==null) throw FormatException(tr('Строка $lineNumber: некорректный формат WireGuard. Ожидается [Interface], [Peer] или поле = значение.','Line $lineNumber: invalid WireGuard format. Expected [Interface], [Peer] or field = value.'));
      final k=line.substring(0,eq).trim().toLowerCase(); final v=line.substring(eq+1).trim();
      final allowed=identical(section,iface)?['privatekey','address','dns','mtu','listenport','includedapplications','excludedapplications']:['publickey','presharedkey','allowedips','endpoint','persistentkeepalive'];
      if(!allowed.contains(k)) {
        final field=RegExp(r'^[a-z][a-z0-9_]{0,23}$').hasMatch(k)?k:tr('(скрыто)','(hidden)');
        throw FormatException(tr('Строка $lineNumber: неподдерживаемое поле: $field','Line $lineNumber: unsupported field: $field'));
      }
      if(section.containsKey(k) && !['address','allowedips','dns'].contains(k)) throw FormatException(tr('Повторное поле: $k','Duplicate field: $k'));
      section[k]=section.containsKey(k)?'${section[k]},$v':v;
    }
    key(iface['privatekey'],'PrivateKey'); final addresses=csv(iface['address']??'');
    if(addresses.isEmpty || peers.isEmpty) throw FormatException(tr('Необходимы Address и Peer','Address and Peer are required'));
    addresses.forEach(cidr);
    final result=<Json>[];
    for(final p in peers) {
      key(p['publickey'],'PublicKey'); if(p.containsKey('presharedkey')) key(p['presharedkey'],'PresharedKey');
      final e=p['endpoint']??''; final m=RegExp(r'^(?:\[([^\]]+)\]|([^:\s]+)):(\d+)$').firstMatch(e);
      final port=int.tryParse(m?.group(3)??''); if(m==null || port==null || port<1 || port>65535) throw FormatException(tr('Endpoint должен иметь формат host:port','Endpoint must be host:port'));
      final ips=csv(p['allowedips']??''); if(ips.isEmpty) throw FormatException(tr('Необходим AllowedIPs','AllowedIPs is required')); ips.forEach(cidr);
      final keep=int.tryParse(p['persistentkeepalive']??'25'); if(keep==null||keep<0||keep>65535) throw FormatException(tr('Некорректный PersistentKeepalive','Invalid PersistentKeepalive'));
      result.add({'address':m.group(1)??m.group(2),'port':port,'public_key':p['publickey'],if(p.containsKey('presharedkey')) 'pre_shared_key':p['presharedkey'],'allowed_ips':ips,'persistent_keepalive_interval':keep});
    }
    final mtu=int.tryParse(iface['mtu']??'1280'); if(mtu==null||mtu<1280||mtu>9000) throw const FormatException('MTU: 1280–9000');
    final listen=int.tryParse(iface['listenport']??'0'); if(listen==null||listen<0||listen>65535) throw FormatException(tr('Некорректный ListenPort','Invalid ListenPort'));
    return {'type':'wireguard','tag':id,'system':false,'address':addresses,'private_key':iface['privatekey'],'mtu':mtu,if(listen!=0&&detour==null) 'listen_port':listen,'peers':result,if(detour!=null) 'detour':detour,'domain_resolver':'bootstrap'};
  }
}
class Settings {
  String home='', foreign='', mode='selected', homeMode='selected', networks='', foreignNetworks='', homeDomains='', homeApps='', language='ru', foreignDomains='', directDomains='', apps='', trustedWifi='', relayHost='', relayPassword='', relayMethod='2022-blake3-aes-128-gcm';
  int relayPort=8388;
  bool auto=false, boot=false, relay=false;
  bool userspaceTcp=true, ipv4Dns=true, preferProfileDns=true, blockQuic=false;
  List<WgProfile> profiles=[];
  Json toJson()=>{'home':home,'foreign':foreign,'mode':mode,'homeMode':homeMode,'networks':networks,'foreignNetworks':foreignNetworks,'homeDomains':homeDomains,'homeApps':homeApps,'language':language,'foreignDomains':foreignDomains,'directDomains':directDomains,'apps':apps,'trustedWifi':trustedWifi,'relayHost':relayHost,'relayPassword':relayPassword,'relayMethod':relayMethod,'relayPort':relayPort,'auto':auto,'boot':boot,'relay':relay,'userspaceTcp':userspaceTcp,'ipv4Dns':ipv4Dns,'preferProfileDns':preferProfileDns,'blockQuic':blockQuic,'profiles':profiles.map((p)=>p.toJson()).toList()};
  Settings();
  factory Settings.fromJson(Json j) {
    final s=Settings();
    s.home=j['home']??''; s.foreign=j['foreign']??''; s.mode=j['mode']??'selected';
    s.homeMode=j['homeMode']??'selected'; s.networks=j['networks']??''; s.foreignNetworks=j['foreignNetworks']??''; s.homeDomains=j['homeDomains']??'';
    s.homeApps=j['homeApps']??''; s.language=j['language']=='en'?'en':'ru';
    s.foreignDomains=j['foreignDomains']??''; s.directDomains=j['directDomains']??'';
    s.apps=j['apps']??''; s.trustedWifi=j['trustedWifi']??'';
    s.relayHost=j['relayHost']??''; s.relayPassword=j['relayPassword']??'';
    s.relayMethod=j['relayMethod']??'2022-blake3-aes-128-gcm'; s.relayPort=j['relayPort']??8388;
    s.auto=j['auto']??false; s.boot=j['boot']??false; s.relay=j['relay']??false;
    s.userspaceTcp=j['userspaceTcp']!=false; s.ipv4Dns=j['ipv4Dns']!=false; s.preferProfileDns=j['preferProfileDns']!=false; s.blockQuic=j['blockQuic']==true;
    s.profiles=(j['profiles'] as List? ?? []).map((p)=>WgProfile.fromJson(Map<String,dynamic>.from(p))).toList();
    return s;
  }
  static const routingModes=['selected','excluded','all'];
  // Only one realm may own the catch-all route, including the legacy excluded mode.
  bool canUseMode({required bool first, required String value}) =>
      routingModes.contains(value) && (value=='selected'||(first?mode:homeMode)=='selected');
  void setMode({required bool first, required String value}) {
    if(!canUseMode(first:first,value:value)) throw FormatException(tr('Только один портал может быть маршрутом по умолчанию.','Only one portal may own the default route.'));
    if(first){homeMode=value;}else{mode=value;}
  }
  Json build({bool? android}) {
    final ids=profiles.map((p)=>p.id).toSet();
    if(home.isNotEmpty&&!ids.contains(home)||foreign.isNotEmpty&&!ids.contains(foreign)||home.isNotEmpty&&home==foreign) throw FormatException(tr('Выберите разные существующие профили','Select different existing profiles'));
    if(!routingModes.contains(mode)||!routingModes.contains(homeMode)) throw FormatException(tr('Неизвестный режим маршрутизации','Unknown routing mode'));
    if(homeMode!='selected'&&mode!='selected') throw FormatException(tr('Только один портал может быть маршрутом по умолчанию.','Only one portal may own the default route.'));
    if(home.isEmpty&&foreign.isEmpty) throw FormatException(tr('Выберите хотя бы один туннель','Select at least one tunnel'));
    final candidates=profiles.where((p)=>p.id!=home).toList();
    if(auto&&foreign.isNotEmpty){for(final p in candidates){final ep=p.endpoint(); final ranges=(ep['peers'] as List).expand((peer)=>(peer['allowed_ips'] as List).cast<String>()); if(!ranges.contains('0.0.0.0/0')) throw FormatException(tr('Автовыбор: каждый кандидат должен иметь IPv4 default route (0.0.0.0/0). Отключите автовыбор или удалите профиль с ограниченными маршрутами.','Auto selection: every candidate needs an IPv4 default route (0.0.0.0/0). Disable auto selection or remove restricted profiles.'));}}
    final active=profiles.where((p)=>p.id==home||p.id==foreign||(auto&&foreign.isNotEmpty&&p.id!=home)).toList();
    final homeOn=home.isNotEmpty, foreignOn=foreign.isNotEmpty;
    final nets=homeOn?csv(networks):<String>[], otherNets=foreignOn?csv(foreignNetworks):<String>[];
    for(final n in [...nets,...otherNets]) {WgProfile.cidr(n); if(n.endsWith('/0')) throw FormatException(tr('Для /0 используйте режим «Весь трафик».','For /0 use the All traffic mode.'));}
    final homeList=homeOn?csv(homeApps).toSet().toList():<String>[];
    final foreignList=foreignOn?csv(apps).toSet().toList():<String>[];
    final homePackages=homeMode=='selected'?homeList:<String>[];
    final foreignPackages=mode=='selected'?foreignList:<String>[];
    final homeDomainList=homeOn?csv(homeDomains):<String>[];
    final foreignDomainList=foreignOn?csv(foreignDomains):<String>[];
    if(homeOn&&homeMode=='selected'&&nets.isEmpty&&homeDomainList.isEmpty&&homePackages.isEmpty) throw FormatException(tr('Портал I: выберите приложения, домены или подсети.','Portal I: choose apps, domains or subnets.'));
    if(foreignOn&&mode=='selected'&&otherNets.isEmpty&&foreignPackages.isEmpty&&foreignDomainList.isEmpty) throw FormatException(tr('Портал II: выберите приложения, домены или подсети.','Portal II: choose apps, domains or subnets.'));
    final foreignTag=auto&&foreignOn?'fastest':foreign;
    bool hasFullV4(WgProfile profile){final ranges=(profile.endpoint()['peers'] as List).expand((peer)=>(peer['allowed_ips'] as List).cast<String>()).toSet();return ranges.contains('0.0.0.0/0')||(ranges.contains('0.0.0.0/1')&&ranges.contains('128.0.0.0/1'));}
    if(homeOn&&homeMode!='selected'&&!hasFullV4(profiles.firstWhere((p)=>p.id==home))) throw FormatException(tr('Портал I: режим по умолчанию требует полного IPv4 AllowedIPs.','Portal I: default mode requires full IPv4 AllowedIPs.'));
    if(foreignOn&&mode!='selected'&&!hasFullV4(profiles.firstWhere((p)=>p.id==foreign))) throw FormatException(tr('Портал II: режим по умолчанию требует полного IPv4 AllowedIPs.','Portal II: default mode requires full IPv4 AllowedIPs.'));
    if(relay&&(relayHost.trim().isEmpty||relayPassword.isEmpty||relayPort<1||relayPort>65535)) throw FormatException(tr('Заполните настройки Shadowsocks','Complete Shadowsocks settings'));
    final isAndroid=android??Platform.isAndroid;
    final noGlobalRules=nets.isEmpty&&otherNets.isEmpty&&homeDomainList.isEmpty&&foreignDomainList.isEmpty&&csv(directDomains).isEmpty&&csv(trustedWifi).isEmpty;
    // Native Android filters bypass the TUN for unselected apps whenever
    // no domain/subnet/Wi-Fi rule needs to inspect their traffic.
    final nativeHome=isAndroid&&homeOn&&!foreignOn&&noGlobalRules&&homeMode!='all'&&homeList.isNotEmpty;
    final nativeSplit=isAndroid&&foreignOn&&!homeOn&&noGlobalRules&&mode!='all'&&foreignList.isNotEmpty;
    final dualAppFilter=isAndroid&&homeOn&&foreignOn&&noGlobalRules&&homeMode=='selected'&&mode=='selected';
    final homeDefault=homeOn&&(nativeHome||homeMode!='selected');
    final foreignDefault=foreignOn&&(nativeSplit||mode!='selected');
    final rules=<Json>[if(blockQuic) {'inbound':['tun-in'],'network':'udp','port':443,'action':'reject','no_drop':true},{'action':'sniff'},{'protocol':'dns','action':'hijack-dns'}];
    final dnsRules=<Json>[];
    void route(String field,List<String> values,String tag) {if(values.isNotEmpty) rules.add({field:values,'action':'route','outbound':tag});}
    void dnsRoute(String field,List<String> values,String tag) {if(values.isNotEmpty) dnsRules.add({field:values,'action':'route','server':tag});}
    void both(String field,List<String> values,String tag,String dnsTag){route(field,values,tag);dnsRoute(field,values,dnsTag);}
    if(homeOn){route('ip_cidr',nets,home);both('domain_suffix',homeDomainList,home,'home-dns');}
    both('domain_suffix',csv(directDomains),'direct','direct-dns');
    if(homeOn&&!nativeHome) both('package_name',homePackages,home,'home-dns');
    both('wifi_ssid',csv(trustedWifi),'direct','direct-dns');
    if(foreignOn){route('ip_cidr',otherNets,foreignTag);both('domain_suffix',foreignDomainList,foreignTag,'remote-dns'); if(!nativeSplit) both('package_name',foreignPackages,foreignTag,'remote-dns');}
    // Exclusions apply only after explicit rules for the other portal.
    if(homeOn&&homeMode=='excluded'&&!nativeHome) both('package_name',homeList,'direct','direct-dns');
    if(foreignOn&&mode=='excluded'&&!nativeSplit) both('package_name',foreignList,'direct','direct-dns');
    String? homeDns;
    bool homePublicDns=false;
    if(homeOn&&(homeDomainList.isNotEmpty||homePackages.isNotEmpty||homeDefault)){
      final profile=profiles.firstWhere((p)=>p.id==home);
      final dns=profile.routedDns();
      if(dns!=null&&(preferProfileDns||!hasFullV4(profile)||homeDomainList.isNotEmpty)) {homeDns=dns;}
      else {
        if(homeDomainList.isNotEmpty||!hasFullV4(profile)) {
          throw FormatException(tr('Для приложений, доменов или полного маршрута портала I укажите доступный DNS в конфигурации портала I.','For Portal I apps, domains or default routing, specify a reachable DNS in the Portal I .conf.'));
        }
        homePublicDns=true;
      }
    }
    // Auto selection may change the actual endpoint. Keep a common public DNS
    // in that mode, rather than pinning another server's private DNS address.
    final remoteDns=foreignOn&&!auto&&preferProfileDns?profiles.firstWhere((p)=>p.id==foreign).routedDns():null;
    final appUnion=<String>{...homePackages,...foreignPackages}.toList();
    if(dualAppFilter) rules.add({'inbound':['tun-in'],'action':'reject'});
    final included=dualAppFilter?appUnion:nativeHome&&homeMode=='selected'?homeList:nativeSplit&&mode=='selected'?foreignList:<String>[];
    final excluded=nativeHome&&homeMode=='excluded'?homeList:nativeSplit&&mode=='excluded'?foreignList:<String>[];
    return {'log':{'level':const bool.fromEnvironment('dart.vm.product')?'warn':'info'},'dns':{if(ipv4Dns) 'strategy':'ipv4_only','servers':[{'type':'local','tag':'bootstrap'},{'type':'local','tag':'direct-dns'},if(foreignOn) {'type':remoteDns==null?'https':'udp','tag':'remote-dns','server':remoteDns??'1.1.1.1','detour':foreignTag},if(homeDns!=null) {'type':'udp','tag':'home-dns','server':homeDns,'detour':home},if(homePublicDns) {'type':'https','tag':'home-dns','server':'1.1.1.1','detour':home}], 'rules':dnsRules,'final':homeDefault?'home-dns':foreignDefault?'remote-dns':'direct-dns','reverse_mapping':true},'inbounds':[{'type':'tun','tag':'tun-in','address':['172.19.0.1/30','fdfe:dcba:9876::1/126'],'mtu':1280,'auto_route':true,'strict_route':true,'stack':userspaceTcp?'gvisor':'mixed',if(included.isNotEmpty) 'include_package':included,if(excluded.isNotEmpty) 'exclude_package':excluded}], 'endpoints':active.map((p)=>p.endpoint(detour:relay&&p.id!=home?'relay':null)).toList(),'outbounds':[{'type':'direct','tag':'direct'},if(relay) {'type':'shadowsocks','tag':'relay','server':relayHost,'server_port':relayPort,'method':relayMethod,'password':relayPassword,'domain_resolver':'bootstrap'},if(auto&&foreignOn) {'type':'urltest','tag':'fastest','outbounds':candidates.map((p)=>p.id).toList(),'url':'https://www.gstatic.com/generate_204','interval':'3m','tolerance':50}], 'route':{'rules':rules,'final':homeDefault?home:foreignDefault?foreignTag:'direct','auto_detect_interface':true,'override_android_vpn':false,'default_domain_resolver':'bootstrap'},'experimental':{'clash_api':{}}};
  }
}

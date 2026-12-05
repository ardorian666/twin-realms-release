import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:evgendalf_vpn/config.dart';
import 'package:evgendalf_vpn/l10n.dart';
String key(int v)=>base64Encode(List.filled(32,v));
WgProfile profile(String id,{String allowed='0.0.0.0/0, ::/0',String ip='10.8.0.2/32',int k=1})=>WgProfile(id,id,'''[Interface]
PrivateKey = ${key(k)}
Address = $ip
DNS = 192.168.1.1
[Peer]
PublicKey = ${key(k+2)}
Endpoint = 203.0.113.1:51820
AllowedIPs = $allowed
PersistentKeepalive = 25
''');
Settings dual()=>Settings()..profiles=[profile('home',allowed:'192.168.1.0/24',k:1),profile('foreign',ip:'10.9.0.2/32',k:4)]..home='home'..foreign='foreign'..apps='com.example.browser'..networks='192.168.1.0/24';
void main(){
 test('two different private keys, one TUN, home priority',(){final c=dual().build(); final eps=c['endpoints'] as List; expect(eps.length,2);expect(eps[0]['private_key'],isNot(eps[1]['private_key']));expect(c['inbounds'],hasLength(1)); final r=c['route']['rules'] as List;expect(r[2]['ip_cidr'],['192.168.1.0/24']);expect(r[2]['outbound'],'home');expect(r[3]['package_name'],['com.example.browser']);expect(r[3]['outbound'],'foreign');expect(c['route']['final'],'direct');});
 test('all and excluded mode',(){final s=dual()..mode='all';expect(s.build()['route']['final'],'foreign');s.mode='excluded';expect((s.build()['route']['rules'] as List).last['outbound'],'direct');});
 test('home only',(){final c=(dual()..foreign='').build();expect(c['endpoints'],hasLength(1));expect(c['route']['final'],'direct');});
 test('same profile twice rejected',(){expect(()=>(dual()..foreign='home').build(),throwsFormatException);});
 test('empty selected apps rejected',(){expect(()=>(dual()..apps='').build(),throwsFormatException);});
 test('invalid key rejected',(){expect(()=>WgProfile('x','x','[Interface]\nPrivateKey = x').endpoint(),throwsFormatException);});
 test('IPv6 endpoint parsed',(){final p=profile('x');expect(WgProfile('x','x',p.text.replaceAll('203.0.113.1:51820','[2001:db8::1]:51820')).endpoint()['peers'][0]['address'],'2001:db8::1');});
 test('home DNS and wifi',(){final c=(dual()..homeDomains='home.arpa'..trustedWifi='My WiFi').build();expect((c['dns']['servers'] as List).last['detour'],'home');expect((c['route']['rules'] as List).any((r)=>r['wifi_ssid']!=null),isTrue);});
 test('automatic selection excludes home',(){final s=dual()..auto=true; s.profiles.add(profile('foreign2',k:8));final c=s.build();expect((c['outbounds'] as List).last['outbounds'],['foreign','foreign2']);});
 test('relay only foreign',(){final c=(dual()..relay=true..relayHost='relay.example'..relayPassword='test').build();expect(c['endpoints'][0]['detour'],isNull);expect(c['endpoints'][1]['detour'],'relay');});
 test('settings roundtrip',(){final s=dual();final decoded=Settings.fromJson(Map<String,dynamic>.from(jsonDecode(jsonEncode(s.toJson()))));expect(decoded.build(),s.build());});
 test('Android one foreign VPN selected uses native package filter',(){final c=(dual()..home='').build(android:true);final tun=c['inbounds'][0];expect(tun['include_package'],['com.example.browser']);expect(tun['exclude_package'],isNull);expect(c['route']['final'],'foreign');expect(c['dns']['final'],'remote-dns');expect((c['route']['rules'] as List).any((r)=>r['package_name']!=null),isFalse);});
 test('Android excluded apps bypass native VPN',(){final c=(dual()..home=''..mode='excluded').build(android:true);expect(c['inbounds'][0]['exclude_package'],['com.example.browser']);expect(c['inbounds'][0]['include_package'],isNull);expect(c['route']['final'],'foreign');});
 test('Android dual retains all app access to home and local direct DNS',(){final c=dual().build(android:true);expect(c['inbounds'][0]['include_package'],isNull);expect(c['inbounds'][0]['exclude_package'],isNull);expect(c['route']['final'],'direct');expect(c['dns']['final'],'direct-dns');expect((c['dns']['servers'] as List).firstWhere((d)=>d['tag']=='direct-dns')['type'],'local');});
 test('Domain and Wi-Fi rules prevent native filter',(){for(final s in [(dual()..home=''..foreignDomains='example.org'),(dual()..home=''..directDomains='example.org'),(dual()..home=''..trustedWifi='Home')]){final c=s.build(android:true);expect(c['inbounds'][0]['include_package'],isNull);expect(c['route']['final'],'direct');}});
 test('Non-Android still uses internal routes',(){final c=(dual()..home='').build(android:false);expect(c['inbounds'][0]['include_package'],isNull);expect(c['route']['final'],'direct');});
 test('home and foreign package lists can work without subnet or domain rules',(){
  final s=dual()..networks=''..homeApps='com.android.chrome'..apps='org.telegram.messenger';
  final c=s.build(android:true); final rules=c['route']['rules'] as List;
  expect(c['inbounds'][0]['include_package'],['com.android.chrome','org.telegram.messenger']);
  expect(rules[2]['package_name'],['com.android.chrome']);expect(rules[2]['outbound'],'home');
  expect(rules[3]['package_name'],['org.telegram.messenger']);expect(rules[3]['outbound'],'foreign');
  expect(rules.last['action'],'reject');
  final dns=c['dns']['rules'] as List;
  expect(dns[0]['server'],'home-dns');expect(dns[1]['server'],'remote-dns');
 });
 test('home wins if same app selected in both lists',(){
  final c=(dual()..homeApps='com.example.browser').build(android:true);
  final rules=(c['route']['rules'] as List).where((r)=>r['package_name']!=null).toList();
  expect(rules.first['outbound'],'home');expect(rules.last['outbound'],'foreign');
  expect(c['inbounds'][0]['include_package'],isNull);
 });
 test('home-only selected apps native filter and default home',(){
  final c=(dual()..foreign=''..networks=''..homeApps='com.android.chrome').build(android:true);
  expect(c['inbounds'][0]['include_package'],['com.android.chrome']);
  expect(c['route']['final'],'home');expect(c['dns']['final'],'home-dns');
 });
 test('home domains without explicit subnets',(){
  final c=(dual()..networks=''..homeDomains='home.arpa').build(android:true);
  expect(c['inbounds'][0]['include_package'],isNull);
  expect(c['route']['rules'][2]['domain_suffix'],['home.arpa']);
 });
 test('direct domain precedes home package and home package precedes foreign default',(){
  final c=(dual()..mode='all'..homeApps='com.android.chrome'..directDomains='example.org').build(android:true);
  final rules=c['route']['rules'] as List;
  expect(rules[3]['outbound'],'direct');expect(rules[4]['outbound'],'home');
  expect(c['route']['final'],'foreign');
 });
 test('home profile without DNS can use public DNS over full tunnel',(){
  final p=profile('home'); final s=dual()..networks=''..homeApps='com.android.chrome';
  s.profiles[0]=WgProfile('home','home',p.text.replaceAll('DNS = 192.168.1.1',''));
  final c=s.build(android:true);
  final dns=(c['dns']['servers'] as List).firstWhere((d)=>d['tag']=='home-dns');
  expect(dns['type'],'https');expect(dns['detour'],'home');
 });
 test('limited home profile needs explicit DNS for app routing',(){
  final s=dual()..homeApps='com.android.chrome';final p=s.profiles[0];
  s.profiles[0]=WgProfile('home','home',p.text.replaceAll('DNS = 192.168.1.1',''));
  expect(()=>s.build(android:true),throwsFormatException);
 });
 test('settings migrate without resetting existing profiles and persist locale',(){
  final old=dual().toJson()..remove('homeApps')..remove('language');
  final migrated=Settings.fromJson(old);expect(migrated.homeApps,'');expect(migrated.language,'ru');
  expect(migrated.profiles.length,2);expect(migrated.apps,'com.example.browser');
  migrated.homeApps='com.android.chrome';migrated.language='en';
  final saved=Settings.fromJson(migrated.toJson());expect(saved.homeApps,'com.android.chrome');expect(saved.language,'en');
 });
 test('parser messages respect language',(){
  uiLanguage='en';addTearDown(()=>uiLanguage='ru');
  expect(()=>WgProfile.key('x','PrivateKey'),throwsA(isA<FormatException>().having((e)=>e.message,'message',contains('Invalid PrivateKey'))));
 });
 test('new settings have no preassigned private subnet',(){final s=Settings();expect(s.networks,isEmpty);expect(s.foreignNetworks,isEmpty);expect(s.homeMode,'selected');expect(s.mode,'selected');});
 test('Portal I all blocks all and excluded in Portal II; unlocks again',(){
   final s=Settings();s.setMode(first:true,value:'all');
   expect(s.canUseMode(first:false,value:'all'),isFalse);expect(s.canUseMode(first:false,value:'excluded'),isFalse);expect(s.canUseMode(first:false,value:'selected'),isTrue);
   expect(()=>s.setMode(first:false,value:'all'),throwsFormatException);expect(s.mode,'selected');
   s.setMode(first:true,value:'selected');expect(s.canUseMode(first:false,value:'all'),isTrue);
 });
 test('Portal II all blocks default modes in Portal I',(){
   final s=Settings()..mode='all';expect(s.canUseMode(first:true,value:'all'),isFalse);expect(()=>s.setMode(first:true,value:'all'),throwsFormatException);
   s.setMode(first:false,value:'selected');s.setMode(first:true,value:'all');expect(s.homeMode,'all');
 });
 test('conflicting saved default routes are rejected before config generation',(){
   final s=dual()..homeMode='all'..mode='all';expect(()=>s.build(android:true),throwsFormatException);
   s.mode='excluded';expect(()=>s.build(android:true),throwsFormatException);
 });
 test('Portal I default and explicit Portal II apps, no native allowlist',(){
   final s=dual()..networks=''..homeMode='all'..homeApps='com.example.browser';s.profiles[0]=profile('home');
   final c=s.build(android:true);expect(c['route']['final'],'home');expect(c['dns']['final'],'home-dns');expect(c['inbounds'][0]['include_package'],isNull);
   final rules=(c['route']['rules'] as List).where((r)=>r['package_name']!=null).toList();expect(rules,hasLength(1));expect(rules.single['outbound'],'foreign');expect(rules.single['package_name'],['com.example.browser']);
   expect((c['dns']['rules'] as List).single['server'],'remote-dns');
 });
 test('Portal II default and explicit Portal I apps, stale list ignored',(){
   final s=dual()..networks=''..mode='all'..homeApps='com.android.chrome'..apps='com.android.chrome';
   final c=s.build(android:true);expect(c['route']['final'],'foreign');expect(c['dns']['final'],'remote-dns');expect(c['inbounds'][0]['include_package'],isNull);
   final rules=(c['route']['rules'] as List).where((r)=>r['package_name']!=null).toList();expect(rules,hasLength(1));expect(rules.single['outbound'],'home');
   expect((c['dns']['rules'] as List).single['server'],'home-dns');
 });
 test('Portal I full route requires full IPv4 AllowedIPs',(){expect(()=>(dual()..homeMode='all').build(),throwsFormatException);});
 test('Portal II full route requires full IPv4 AllowedIPs',(){final s=dual()..mode='all';s.profiles[1]=profile('foreign',allowed:'10.0.0.0/8');expect(()=>s.build(),throwsFormatException);});
 test('Portal I only full route without app or domain rules',(){final s=dual()..homeMode='all'..foreign=''..networks='';s.profiles[0]=profile('home');final c=s.build(android:true);expect(c['route']['final'],'home');expect(c['dns']['final'],'home-dns');expect(c['inbounds'][0]['include_package'],isNull);});
 test('Portal I excluded mode with explicit Portal II exception override',(){
   final s=dual()..homeMode='excluded'..networks=''..homeApps='com.example.browser, com.example.direct';s.profiles[0]=profile('home');
   final c=s.build(android:true);expect(c['route']['final'],'home');final rules=(c['route']['rules'] as List).where((r)=>r['package_name']!=null).toList();expect(rules.first['outbound'],'foreign');expect(rules.last['outbound'],'direct');expect((c['dns']['rules'] as List).last['server'],'direct-dns');
 });
 test('Portal I excluded only uses native disallow list',(){final s=dual()..foreign=''..homeMode='excluded'..networks=''..homeApps='com.example.direct';s.profiles[0]=profile('home');final c=s.build(android:true);expect(c['inbounds'][0]['exclude_package'],['com.example.direct']);expect(c['route']['final'],'home');});
 test('Portal II subnets can be the only explicit rule',(){final s=dual()..foreignNetworks='10.1.0.0/16'..apps='';final c=s.build(android:true);expect((c['route']['rules'] as List).last['ip_cidr'],['10.1.0.0/16']);expect((c['route']['rules'] as List).last['outbound'],'foreign');expect(c['inbounds'][0]['include_package'],isNull);});
 test('0.1.2 migration preserves profiles, subnet, apps, language and old default',(){
   final old=(dual()..mode='all'..language='en'..homeApps='com.android.chrome').toJson()..remove('homeMode')..remove('foreignNetworks');
   final s=Settings.fromJson(old);expect(s.homeMode,'selected');expect(s.mode,'all');expect(s.homeApps,'com.android.chrome');expect(s.networks,'192.168.1.0/24');expect(s.language,'en');expect(s.profiles,hasLength(2));expect(s.foreignNetworks,isEmpty);
 });
 test('new modes and second subnet survive JSON roundtrip',(){final s=dual()..homeMode='all'..foreignNetworks='10.0.0.0/8';final restored=Settings.fromJson(s.toJson());expect(restored.homeMode,'all');expect(restored.mode,'selected');expect(restored.foreignNetworks,'10.0.0.0/8');});

 test('browser compatibility defaults and rollback',(){
   final s=dual();final c=s.build(android:true);expect(c['dns']['strategy'],'ipv4_only');expect(c['inbounds'][0]['stack'],'gvisor');
   expect(c['inbounds'][0]['address'],contains('fdfe:dcba:9876::1/126'));
   s.ipv4Dns=false;s.userspaceTcp=false;final old=s.build(android:true);expect(old['dns']['strategy'],isNull);expect(old['inbounds'][0]['stack'],'mixed');
 });
 test('portal II imports DNS and retains its own detour',(){
   final s=dual()..home=''..mode='all';final c=s.build(android:true);
   final dns=(c['dns']['servers'] as List).firstWhere((d)=>d['tag']=='remote-dns');expect(dns['type'],'udp');expect(dns['server'],'192.168.1.1');expect(dns['detour'],'foreign');expect(c['dns']['final'],'remote-dns');expect(c['route']['final'],'foreign');
   s.preferProfileDns=false;final d=(s.build()['dns']['servers'] as List).firstWhere((d)=>d['tag']=='remote-dns');expect(d['type'],'https');expect(d['server'],'1.1.1.1');expect(d['detour'],'foreign');
 });
 test('routed DNS rejects address outside allowed prefix',(){
   final p=profile('x',allowed:'10.0.0.0/8');expect(p.routedDns(),isNull);
   final q=profile('x',allowed:'192.168.1.0/24');expect(q.routedDns(),'192.168.1.1');
 });
 test('auto selector does not pin private DNS of one candidate',(){
   final c=(dual()..auto=true).build();final d=(c['dns']['servers'] as List).firstWhere((d)=>d['tag']=='remote-dns');expect(d['type'],'https');expect(d['detour'],'fastest');
 });
 test('optional QUIC rejection precedes sniff and keeps default route',(){
   final s=dual()..mode='all'..blockQuic=true;final c=s.build(android:true);final rules=c['route']['rules'] as List;expect(rules.first['network'],'udp');expect(rules.first['port'],443);expect(rules.first['action'],'reject');expect(rules[1]['action'],'sniff');expect(c['route']['final'],'foreign');
 });
 test('browser settings survive migration and roundtrip',(){
   final old=dual().toJson()..remove('userspaceTcp')..remove('ipv4Dns')..remove('preferProfileDns')..remove('blockQuic');final s=Settings.fromJson(old);expect(s.userspaceTcp,isTrue);expect(s.ipv4Dns,isTrue);expect(s.preferProfileDns,isTrue);expect(s.blockQuic,isFalse);s.userspaceTcp=false;s.ipv4Dns=false;s.preferProfileDns=false;s.blockQuic=true;final restored=Settings.fromJson(s.toJson());expect(restored.userspaceTcp,isFalse);expect(restored.ipv4Dns,isFalse);expect(restored.preferProfileDns,isFalse);expect(restored.blockQuic,isTrue);
 });
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart';
import 'package:sing_box/sing_box.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'config.dart';
import 'l10n.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

const gold=Color(0xffe6b778), ink=Color(0xff0c1020), panel=Color(0xff171e32), emerald=Color(0xff80dfff);
const violet=Color(0xffb7a5ff), muted=Color(0xff9caac3);
const storage=FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences:true));
const native=MethodChannel('evgendalf/platform');
final vpn=SingBox.instance;
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Settings settings=Settings(); String? error;
  try { final saved=await storage.read(key:'grimoire'); if(saved!=null) settings=Settings.fromJson(Map<String,dynamic>.from(jsonDecode(saved))); } catch (_) {error=tr('Не удалось прочитать хранилище профилей.','Could not read profile storage.');}
  uiLanguage=settings.language;
  try { await vpn.initialize(SingBoxOptions(android:SingBoxAndroidOptions(notificationTitle:'Twin Realms',showTrafficInNotification:true,stopActionTitle:tr('Закрыть портал','Close portal')))); } catch (_) {error=tr('Не удалось инициализировать VPN-ядро.','Could not initialize VPN core.');}
  runApp(Evgendalf(settings,error));
}
class Evgendalf extends StatefulWidget {
  final Settings settings; final String? error;
  const Evgendalf(this.settings,this.error,{super.key});
  @override State<Evgendalf> createState()=>_EvgendalfState();
}
class _EvgendalfState extends State<Evgendalf> {
  void refreshLanguage()=>setState((){});
  @override Widget build(BuildContext context)=>MaterialApp(locale:Locale(widget.settings.language),supportedLocales:[Locale('ru'),Locale('en')],localizationsDelegates:GlobalMaterialLocalizations.delegates,debugShowCheckedModeBanner:false,title:'Twin Realms',theme:ThemeData(useMaterial3:true,brightness:Brightness.dark,colorScheme:ColorScheme.fromSeed(seedColor:violet,brightness:Brightness.dark,surface:ink),scaffoldBackgroundColor:ink,cardColor:panel,inputDecorationTheme:InputDecorationTheme(filled:true,fillColor:const Color(0xff101728),border:OutlineInputBorder(borderRadius:BorderRadius.circular(14))),appBarTheme:AppBarTheme(backgroundColor:ink,foregroundColor:Colors.white),navigationBarTheme:NavigationBarThemeData(backgroundColor:panel,indicatorColor:const Color(0xff39405d)),textTheme:TextTheme(headlineMedium:TextStyle(fontFamily:'serif',color:Colors.white,fontWeight:FontWeight.bold),titleLarge:TextStyle(color:Colors.white,fontWeight:FontWeight.w600),bodyMedium:TextStyle(height:1.4))),home:Hall(widget.settings,widget.error,refreshLanguage));
}
class Hall extends StatefulWidget {
  final Settings settings; final String? error;
  final VoidCallback refreshLanguage;
  const Hall(this.settings,this.error,this.refreshLanguage,{super.key});
  @override State<Hall> createState()=>_HallState();
}
class _HallState extends State<Hall> {
  late Settings s=widget.settings;
  int tab=0, appFieldRevision=0; bool busy=false; String state='disconnected', stats='—'; String? problem;
  final subs=<StreamSubscription<dynamic>>[];
  final coreLog=<String>[];
  bool get running=>state=='connected';
  bool get locked=>busy||state!='disconnected';
  @override void initState(){super.initState(); problem=widget.error; try {if(kDebugMode) subs.add(vpn.watchLogs().listen((e){coreLog.add(e.toString());if(coreLog.length>200)coreLog.removeAt(0);},onError:(_){}));state=vpn.status.name; subs.add(vpn.watchConnectionStatus().listen((v){if(mounted)setState(()=>state=v.name);},onError:(_){if(mounted)setState(()=>problem=tr('Ошибка потока статуса','Status stream error'));})); subs.add(vpn.watchConnectionStats().listen((v){if(mounted)setState(()=>stats=tr('↓ ${size(v.downloadSpeed)}/с   ↑ ${size(v.uploadSpeed)}/с\nПолучено ${size(v.downloadTotal)} · Отправлено ${size(v.uploadTotal)}','↓ ${size(v.downloadSpeed)}/s   ↑ ${size(v.uploadSpeed)}/s\nReceived ${size(v.downloadTotal)} · Sent ${size(v.uploadTotal)}'));},onError:(_){}));}catch(_){problem=tr('Ядро не готово','Core not ready');}}
  Future<void> showCoreLog() async {
    final snapshot=coreLog.isEmpty?tr('Журнал пока пуст. Откройте портал и повторите проблему.','Log is empty. Open the portal and reproduce the issue.'):coreLog.join('\n');
    await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(tr('Журнал VPN','VPN log')),
      content:SizedBox(width:480,height:350,child:SingleChildScrollView(child:SelectableText(snapshot))),
      actions:[TextButton(onPressed:() async {await Clipboard.setData(ClipboardData(text:snapshot));if(mounted)notice(tr('Журнал скопирован. Перед отправкой удалите личные IP и домены.','Log copied. Remove personal IPs and domains before sharing.'));},child:Text(tr('Копировать','Copy'))),TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(tr('Закрыть','Close')))],
    ));
  }
  String size(num n)=>n>=1048576?tr('${(n/1048576).toStringAsFixed(1)} МБ','${(n/1048576).toStringAsFixed(1)} MB'):n>=1024?tr('${(n/1024).toStringAsFixed(1)} КБ','${(n/1024).toStringAsFixed(1)} KB'):tr('$n Б','$n B');
  @override void dispose(){for(final sub in subs){sub.cancel();}super.dispose();}
  void notice(String t){if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t)));}
  Future<void> save() async {await storage.write(key:'grimoire',value:jsonEncode(s.toJson()));}
  Future<void> action(Future<void> Function() f) async {if(busy)return;setState((){busy=true;problem=null;});try{await f();} on FormatException catch(e){if(mounted)setState(()=>problem=e.message);} catch(e){if(mounted)setState(()=>problem=tr('Операция не выполнена (${e.runtimeType}). Проверьте конфигурацию и системные разрешения.','Operation failed (${e.runtimeType}). Check configuration and system permissions.'));} finally {if(mounted)setState(()=>busy=false);}}
  Future<void> connect() async =>action(() async {
    if(state!='disconnected'){await vpn.disconnect();return;}
    final config=jsonEncode(s.build()); await save();
    await vpn.requestNotificationPermission();
    // Native engine may retain the active configuration for restart/boot.
    await vpn.saveSettings(SingBoxSettings(startOnBoot:s.boot,quickSettingsTile:true));
    await vpn.connect(config,applyRules:false);
  });
  Future<void> editProfile({WgProfile? old,String? initial,String? suggestedName}) async {
    final name=TextEditingController(text:old?.name??suggestedName??'');
    final conf=TextEditingController(text:old?.text??initial??'');
    String? validationError;
    final result=await showDialog<WgProfile>(context:context,builder:(ctx)=>StatefulBuilder(builder:(dialogContext,local)=>AlertDialog(
      title:Text(old==null?tr('Новый портал','New portal'):tr('Редактировать портал','Edit portal')),
      content:SizedBox(width:600,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:name,decoration:InputDecoration(labelText:tr('Имя сервера','Server name'))),
        SizedBox(height:12),
        TextField(controller:conf,minLines:7,maxLines:12,autocorrect:false,enableSuggestions:false,style:TextStyle(fontFamily:'monospace',fontSize:12),decoration:InputDecoration(labelText:'WireGuard .conf',hintText:'[Interface]\nPrivateKey = …\nAddress = …\n[Peer]')),
        SizedBox(height:8),
        Text(tr('Не публикуйте конфигурацию и приватный ключ. В debug-сборке разрешены скриншоты.','Do not share the configuration or private key. Screenshots are enabled in debug builds.')),
        if(validationError!=null) ...[
          SizedBox(height:12),
          SelectableText(validationError!,style:TextStyle(color:Theme.of(dialogContext).colorScheme.error)),
          TextButton.icon(onPressed:() async {await Clipboard.setData(ClipboardData(text:validationError!));},icon:Icon(Icons.copy),label:Text(tr('Копировать только ошибку','Copy error only'))),
        ],
      ]))),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(tr('Отмена','Cancel'))),
        FilledButton(onPressed:(){
          if(name.text.trim().isEmpty){local(()=>validationError=tr('Введите имя сервера.','Enter a server name.'));return;}
          final p=WgProfile(old?.id??'wg-${DateTime.now().microsecondsSinceEpoch}',name.text.trim(),conf.text);
          try{p.endpoint();Navigator.pop(ctx,p);}
          on FormatException catch(e){local(()=>validationError=e.message);}
          catch(e){local(()=>validationError=tr('Ошибка проверки конфигурации (${e.runtimeType}).','Configuration validation error (${e.runtimeType}).'));}
        },child:Text(tr('Сохранить','Save')))]
    )));
    name.dispose();conf.dispose(); if(result==null||!mounted)return;
    await action(()async {setState((){s.profiles.removeWhere((p)=>p.id==result.id);s.profiles.add(result);});await save();});
  }
  Future<void> importFile() async {
    try{
      final r=await FilePicker.platform.pickFiles(type:FileType.any,withData:true);
      if(r==null||!mounted)return;
      final p=r.files.single;
      if(p.size>65536){notice(tr('Файл слишком большой (максимум 64 КБ).','File is too large (maximum 64 KB).'));return;}
      final data=p.bytes??await File(p.path!).readAsBytes();
      String text;
      try{text=utf8.decode(data);}on FormatException{notice(tr('Файл не в UTF-8. Сохраните .conf в UTF-8.','File is not UTF-8. Save the .conf as UTF-8.'));return;}
      if(mounted)await editProfile(initial:text,suggestedName:p.name.replaceFirst(RegExp(r'\.conf$',caseSensitive:false),''));
    }catch(e){notice(tr('Не удалось импортировать .conf (${e.runtimeType}).','Could not import .conf (${e.runtimeType}).'));}
  }
  Future<void> scan() async {final value=await Navigator.push<String>(context,MaterialPageRoute(builder:(_)=>RuneScanner()));if(value!=null&&mounted)await editProfile(initial:value);}
  Future<void> delete(WgProfile p) async {final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(tr('Удалить ${p.name}?','Delete ${p.name}?')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(tr('Отмена','Cancel'))),TextButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(tr('Удалить','Delete')))]));if(ok==true)await action(()async {setState((){s.profiles.remove(p);if(s.home==p.id)s.home='';if(s.foreign==p.id)s.foreign='';});await save();});}
  Future<void> pickApps({bool forHome=false}) async {try{final raw=await native.invokeListMethod<dynamic>('apps')??[];final list=raw.map((e)=>Map<String,dynamic>.from(e as Map)).toList();final chosen=csv(forHome?s.homeApps:s.apps).toSet();if(!mounted)return;final result=await showDialog<Set<String>>(context:context,builder:(ctx){String q='';return StatefulBuilder(builder:(ctx,local)=>AlertDialog(title:Text(forHome?tr('Приложения портала I','Portal I apps'):tr('Приложения портала II','Portal II apps')),content:SizedBox(width:500,height:420,child:Column(children:[TextField(decoration:InputDecoration(labelText:tr('Поиск','Search')),onChanged:(v)=>local(()=>q=v.toLowerCase())),Expanded(child:ListView(children:[for(final app in list.where((a)=>'${a['name']} ${a['package']}'.toLowerCase().contains(q))) CheckboxListTile(value:chosen.contains(app['package']),title:Text(app['name']),subtitle:Text(app['package']),onChanged:(v)=>local((){if(v==true){chosen.add(app['package']);}else{chosen.remove(app['package']);}}))]))])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(tr('Отмена','Cancel'))),FilledButton(onPressed:()=>Navigator.pop(ctx,chosen),child:Text(tr('Применить','Apply')))]));});if(result!=null&&mounted)await change((){if(forHome){s.homeApps=result.join(', ');}else{s.apps=result.join(', ');}appFieldRevision++;});}catch(_){notice(tr('Не удалось получить список приложений. Введите package names вручную.','Could not list apps. Enter package names manually.'));}}
  Future<void> change(VoidCallback f) async {if(locked)return;setState(f);try{await save();}catch(_){notice(tr('Не удалось сохранить настройки','Could not save settings'));}}
  Widget field(String label,String value,ValueChanged<String> setter,{String? hint,bool secret=false})=>Padding(padding:EdgeInsets.only(bottom:12),child:TextFormField(initialValue:value,key:ValueKey(label==tr('Пакеты приложений I','Portal I app packages')||label==tr('Пакеты приложений II','Portal II app packages')?'$label:$appFieldRevision':label),enabled:!locked,obscureText:secret,autocorrect:false,enableSuggestions:!secret,decoration:InputDecoration(labelText:label,helperText:hint,helperMaxLines:4),onChanged:(v){setter(v);},onEditingComplete:(){save().catchError((_){notice(tr('Ошибка сохранения','Save error'));});FocusScope.of(context).unfocus();}));
  Widget select(String label,String value,List<DropdownMenuItem<String>> items,ValueChanged<String> onChange)=>Padding(padding:EdgeInsets.only(bottom:12),child:DropdownButtonFormField<String>(key:ValueKey('$label:$value'),value:value,decoration:InputDecoration(labelText:label),isExpanded:true,items:items,onChanged:locked?null:(v){if(v!=null)change(()=>onChange(v));}));
  Widget section(String title,List<Widget> children,{Color accent=violet,IconData? icon})=>Container(
    margin:const EdgeInsets.only(bottom:14),padding:const EdgeInsets.all(16),
    decoration:BoxDecoration(color:panel,borderRadius:BorderRadius.circular(22),border:Border.all(color:accent.withOpacity(.22))),
    child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Row(children:[if(icon!=null)...[Icon(icon,color:accent,size:22),const SizedBox(width:10)],Expanded(child:Text(title,style:Theme.of(context).textTheme.titleLarge))]),
      const SizedBox(height:14),...children]));
  Duration motion(Duration d)=>MediaQuery.of(context).disableAnimations?Duration.zero:d;
  String portalName(bool first)=>first?tr('Портал I','Portal I'):tr('Портал II','Portal II');
  String modeName(String value)=>switch(value){'all'=>tr('Весь трафик','All traffic'),'excluded'=>tr('Кроме выбранных','Except selected'),_=>tr('Только выбранные','Selected only')};
  String get statusLabel=>running?tr('Порталы открыты','Portals open'):state=='disconnected'?tr('Готов к подключению','Ready to connect'):state=='connecting'?tr('Открываем порталы','Opening portals'):state=='disconnecting'?tr('Закрываем порталы','Closing portals'):state;
  Widget portalCard(bool first){
    final accent=first?emerald:violet;
    final id=first?s.home:s.foreign, other=first?s.foreign:s.home;
    final mode=first?s.homeMode:s.mode;
    final count=csv(first?s.homeApps:s.apps).length;
    return AnimatedContainer(duration:motion(const Duration(milliseconds:350)),margin:const EdgeInsets.only(bottom:12),padding:const EdgeInsets.all(16),
      decoration:BoxDecoration(borderRadius:BorderRadius.circular(22),gradient:LinearGradient(colors:[accent.withOpacity(running&&id.isNotEmpty ? .15 : .06),panel],begin:Alignment.topLeft,end:Alignment.bottomRight),border:Border.all(color:accent.withOpacity(running&&id.isNotEmpty ? .65 : .25))),
      child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Row(children:[Container(width:42,height:42,decoration:BoxDecoration(color:accent.withOpacity(.10),borderRadius:BorderRadius.circular(14)),child:Icon(first?Icons.blur_circular:Icons.adjust,color:accent)),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(portalName(first),style:TextStyle(fontSize:18,fontWeight:FontWeight.w700,color:accent)),Text(id.isEmpty?tr('Профиль не назначен','No profile assigned'):modeName(mode),style:const TextStyle(color:muted))])),AnimatedSwitcher(duration:motion(const Duration(milliseconds:220)),child:Icon(id.isNotEmpty?Icons.check_circle_outline:Icons.circle_outlined,key:ValueKey(id.isNotEmpty),color:id.isNotEmpty?accent:muted,size:20))]),
        const SizedBox(height:14),
        select(tr('WireGuard-профиль','WireGuard profile'),id,[DropdownMenuItem(value:'',child:Text(tr('Не использовать','Do not use'))),for(final p in s.profiles)DropdownMenuItem(value:p.id,enabled:p.id!=other||p.id==id,child:Text(p.name,overflow:TextOverflow.ellipsis))],(v){if(first){s.home=v;}else{s.foreign=v;}}),
        Row(children:[Expanded(child:Text(mode=='all'?tr('Маршрут по умолчанию','Default route'):tr('$count в списке приложений','$count apps in list'),style:const TextStyle(color:muted,fontSize:12))),TextButton.icon(onPressed:()=>goTo(2),icon:const Icon(Icons.tune,size:16),label:Text(tr('Правила','Rules')))]),
      ]));
  }
  Future<void> goTo(int i) async {try{await save();}catch(_){notice(tr('Ошибка сохранения','Save error'));}if(mounted)setState(()=>tab=i);}
  Widget home()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Container(padding:const EdgeInsets.fromLTRB(12,18,12,16),decoration:BoxDecoration(borderRadius:BorderRadius.circular(28),gradient:const RadialGradient(center:Alignment(0,-.2),radius:1.2,colors:[Color(0xff252b48),ink]),border:Border.all(color:violet.withOpacity(.18))),child:Column(children:[
      Text(tr('ДВА ПОРТАЛА  /  ОДНА СЕТЬ','TWO PORTALS  /  ONE NETWORK'),textAlign:TextAlign.center,style:const TextStyle(color:muted,letterSpacing:2,fontSize:10,fontWeight:FontWeight.w700)),
      const SizedBox(height:8),
      TwinPortal(active:running,working:busy||state=='connecting'||state=='disconnecting',onTap:busy?null:connect),
      AnimatedSwitcher(duration:motion(const Duration(milliseconds:300)),child:Text(statusLabel,key:ValueKey(statusLabel),textAlign:TextAlign.center,style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontSize:25))),
      const SizedBox(height:6),Text(tr('Статус службы VPN · handshake проверяется отдельно','VPN service status · handshake checked separately'),textAlign:TextAlign.center,style:const TextStyle(color:muted,fontSize:11)),
      const SizedBox(height:16),SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:busy?null:connect,icon:Icon(running?Icons.power_off:Icons.power_settings_new),label:Text(state=='disconnected'?tr('Подключить','Connect'):tr('Отключить','Disconnect')))),
    ])),const SizedBox(height:18),
    Padding(padding:const EdgeInsets.only(left:4,bottom:10),child:Text(tr('Твои подключения','Your connections'),style:Theme.of(context).textTheme.titleLarge)),
    portalCard(true),portalCard(false),
    if(s.profiles.isEmpty)TextButton(onPressed:()=>goTo(1),child:Text(tr('Добавить конфигурацию','Add configuration'))),
    section(tr('Поток трафика','Traffic flow'),[AnimatedSwitcher(duration:motion(const Duration(milliseconds:200)),child:Text(running?stats:tr('Нет активной сессии','No active session'),key:ValueKey(running),style:const TextStyle(fontSize:16,fontWeight:FontWeight.w600))),const SizedBox(height:8),Text(tr('Общая статистика ядра, не отдельно по туннелям.','Core totals, not per-tunnel statistics.'),style:const TextStyle(color:muted,fontSize:12))],accent:emerald,icon:Icons.insights),
  ]);
  Widget grimoire()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[section(tr('Хранилище ключей','Key vault'),[Text(tr('Импортируйте любые конфигурации WireGuard. Назначьте их любому из двух порталов.','Import any WireGuard configurations and assign them to either portal.')),SizedBox(height:12),Wrap(spacing:8,runSpacing:8,children:[FilledButton.icon(onPressed:locked?null:()=>editProfile(),icon:Icon(Icons.add),label:Text(tr('Вставить','Paste'))),OutlinedButton.icon(onPressed:locked?null:importFile,icon:Icon(Icons.file_open),label:Text('.conf')),OutlinedButton.icon(onPressed:locked?null:scan,icon:Icon(Icons.qr_code_scanner),label:Text('QR'))])]),for(final p in s.profiles) Card(child:ListTile(leading:Icon(Icons.vpn_key_outlined,color:violet),title:Text(p.name),subtitle:Text(p.id==s.home?portalName(true):p.id==s.foreign?portalName(false):tr('Сохранён','Saved')),onTap:locked?null:()=>editProfile(old:p),trailing:IconButton(onPressed:locked?null:()=>delete(p),icon:Icon(Icons.delete_outline))))]);
  Widget modeChoice(bool first,String value,Color accent){
    final selected=(first?s.homeMode:s.mode)==value;
    final available=s.canUseMode(first:first,value:value);
    final enabled=!locked&&available;
    final subtitle=switch(value){'all'=>tr('Остальной трафик через этот портал','Remaining traffic uses this portal'),'excluded'=>tr('Остальной трафик через VPN, список — исключения','VPN by default; the list is excluded'),_=>tr('Приложения, домены и подсети из правил','Apps, domains and subnets from rules')};
    return Padding(padding:const EdgeInsets.only(bottom:8),child:Semantics(selected:selected,enabled:enabled,button:true,child:Material(color:Colors.transparent,child:InkWell(borderRadius:BorderRadius.circular(14),onTap:enabled?()=>change(()=>s.setMode(first:first,value:value)):null,child:AnimatedContainer(duration:motion(const Duration(milliseconds:250)),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:selected?accent.withOpacity(.13):ink.withOpacity(.65),border:Border.all(color:selected?accent:accent.withOpacity(.15)),borderRadius:BorderRadius.circular(14)),child:Row(children:[AnimatedSwitcher(duration:motion(const Duration(milliseconds:200)),child:Icon(!available?Icons.lock_outline:selected?Icons.radio_button_checked:Icons.radio_button_unchecked,key:ValueKey('$selected:$available'),color:selected?accent:muted,size:20)),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(modeName(value),style:TextStyle(fontWeight:FontWeight.w600,color:available?Colors.white:muted)),Text(!available?tr('Другой портал уже использует маршрут по умолчанию','The other portal already owns the default route'):subtitle,style:const TextStyle(fontSize:11,color:muted))]))]))))));
  }
  Widget portalRules(bool first){
    final accent=first?emerald:violet;
    final mode=first?s.homeMode:s.mode;
    return section(portalName(first),[
      Text(tr('Режим маршрутизации','Routing mode'),style:const TextStyle(color:muted,fontWeight:FontWeight.w600)),const SizedBox(height:8),
      for(final value in Settings.routingModes) modeChoice(first,value,accent),
      const SizedBox(height:8),
      AnimatedSize(duration:motion(const Duration(milliseconds:260)),alignment:Alignment.topCenter,curve:Curves.easeInOut,child:mode=='all'?Padding(padding:const EdgeInsets.only(bottom:12),child:Text(tr('Список приложений сохранён, но не используется в этом режиме. Явные правила другого портала сохраняют силу.','The app list is kept but not used in this mode. Explicit rules of the other portal still apply.'),style:const TextStyle(color:muted,fontSize:12))):Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        OutlinedButton.icon(onPressed:locked?null:()=>pickApps(forHome:first),icon:const Icon(Icons.apps),label:Text(mode=='excluded'?tr('Выбрать исключения','Choose exclusions'):tr('Выбрать приложения','Choose apps'))),const SizedBox(height:12),
        field(first?tr('Пакеты приложений I','Portal I app packages'):tr('Пакеты приложений II','Portal II app packages'),first?s.homeApps:s.apps,(v){if(first){s.homeApps=v;}else{s.apps=v;}},hint:tr('Через запятую, например com.android.chrome','Comma-separated, e.g. com.android.chrome')),
      ])),
      field(first?tr('Домены портала I','Portal I domains'):tr('Домены портала II','Portal II domains'),first?s.homeDomains:s.foreignDomains,(v){if(first){s.homeDomains=v;}else{s.foreignDomains=v;}},hint:tr('Необязательно, например example.org','Optional, e.g. example.org')),
      field(first?tr('Подсети портала I','Portal I subnets'):tr('Подсети портала II','Portal II subnets'),first?s.networks:s.foreignNetworks,(v){if(first){s.networks=v;}else{s.foreignNetworks=v;}},hint:tr('Необязательно, например 192.168.1.0/24','Optional, e.g. 192.168.1.0/24')),
      Text(tr('Для полного IPv4-маршрута нужен AllowedIPs = 0.0.0.0/0 (или два /1) и выход в интернет на сервере. Для IPv6 нужен соответствующий маршрут.','Full IPv4 routing needs AllowedIPs = 0.0.0.0/0 (or two /1) and server internet forwarding. IPv6 requires its own route.'),style:const TextStyle(color:muted,fontSize:12)),
    ],accent:accent,icon:first?Icons.blur_circular:Icons.adjust);
  }
  Widget rules()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    section(tr('Два независимых маршрута','Two independent routes'),[Text(tr('Оба портала равноправны. Только один может быть маршрутом по умолчанию; правила второго остаются активными.','Either portal can be the default route, but only one at a time; the other portal keeps its explicit rules.')),const SizedBox(height:10),AnimatedSwitcher(duration:motion(const Duration(milliseconds:250)),child:Text(s.home.isNotEmpty&&s.homeMode!='selected'?tr('По умолчанию: портал I','Default: Portal I'):s.foreign.isNotEmpty&&s.mode!='selected'?tr('По умолчанию: портал II','Default: Portal II'):tr('По умолчанию: напрямую','Default: direct'),key:ValueKey('${s.homeMode}:${s.mode}'),style:TextStyle(color:s.home.isNotEmpty&&s.homeMode!='selected'?emerald:s.foreign.isNotEmpty&&s.mode!='selected'?violet:muted,fontWeight:FontWeight.w700)))],icon:Icons.alt_route),
    portalRules(true),portalRules(false),
    section(tr('Исключения и приоритет','Exceptions and priority'),[
      field(tr('Прямые домены','Direct domains'),s.directDomains,(v)=>s.directDomains=v),
      field(tr('Доверенные Wi-Fi SSID','Trusted Wi-Fi SSIDs'),s.trustedWifi,(v)=>s.trustedWifi=v,hint:tr('Обход VPN по Wi-Fi после явных правил портала I','Wi-Fi bypass after explicit Portal I rules')),
      Text(tr('Приоритет: подсети и домены I → прямые домены → приложения I → доверенный Wi-Fi → подсети, домены и приложения II → исключения → маршрут по умолчанию. При совпадении списков I имеет приоритет.','Priority: I subnets/domains → direct domains → I apps → trusted Wi-Fi → II subnets/domains/apps → exclusions → default route. Portal I wins overlapping lists.')),
      const SizedBox(height:10),OutlinedButton(onPressed:locked?null:()=>action(()async{await native.invokeMethod('wifiPermission');}),child:Text(tr('Разрешить определение Wi-Fi','Allow Wi-Fi detection'))),
      FilledButton(onPressed:locked?null:()=>action(()async{await save();notice(tr('Правила сохранены','Rules saved'));}),child:Text(tr('Сохранить правила','Save rules'))),
    ],icon:Icons.rule)]);
  Widget settings()=>Column(children:[section(tr('Язык','Language'),[
    DropdownButtonFormField<String>(value:s.language,decoration:InputDecoration(labelText:tr('Язык интерфейса','Interface language')),items:[DropdownMenuItem(value:'ru',child:Text('Русский')),DropdownMenuItem(value:'en',child:Text('English'))],onChanged:(v)async{if(v==null||v==s.language)return;setState((){s.language=v;uiLanguage=v;});widget.refreshLanguage();try{await save();}catch(_){notice(tr('Не удалось сохранить настройки','Could not save settings'));}}),
    ]),section(tr('Совместимость браузеров','Browser compatibility'),[
      Text(tr('Изменения вступают в силу при следующем подключении. Если сайты не открываются, меняйте по одному параметру и проверяйте снова.','Changes take effect on reconnect. If websites fail, change one setting at a time and retest.')),
      SwitchListTile(contentPadding:EdgeInsets.zero,title:Text(tr('Виртуальный TCP/IP (gVisor)','Virtual TCP/IP (gVisor)')),subtitle:Text(tr('Заменяет смешанный стек TCP/UDP; выключите для возврата к mixed.','Replaces mixed TCP/UDP stack; disable to return to mixed.')),value:s.userspaceTcp,onChanged:locked?null:(v)=>change(()=>s.userspaceTcp=v)),
      SwitchListTile(contentPadding:EdgeInsets.zero,title:Text(tr('DNS: только IPv4','DNS: IPv4 only')),subtitle:Text(tr('Для DNS-разрешения внутри ядра. Не отключает IPv6 на телефоне.','For DNS resolution inside the core. Does not disable IPv6 on your phone.')),value:s.ipv4Dns,onChanged:locked?null:(v)=>change(()=>s.ipv4Dns=v)),
      SwitchListTile(contentPadding:EdgeInsets.zero,title:Text(tr('Предпочитать DNS из WireGuard','Prefer WireGuard DNS')),subtitle:Text(tr('Использует DNS профиля через его портал, если адрес входит в AllowedIPs. Для полных маршрутов можно переключиться на публичный DoH.','Uses profile DNS via its portal when the address is covered by AllowedIPs. Full routes can use public DoH instead.')),value:s.preferProfileDns,onChanged:locked?null:(v)=>change(()=>s.preferProfileDns=v)),
      SwitchListTile(contentPadding:EdgeInsets.zero,title:Text(tr('Отключить QUIC / HTTP3 (тест)','Disable QUIC / HTTP3 (test)')),subtitle:Text(tr('Отклоняет UDP/443 внутри VPN; может влиять на другие приложения. Обычно браузер переключается на HTTPS через TCP.','Rejects UDP/443 inside the VPN; may affect other apps. Browsers usually fall back to HTTPS over TCP.')),value:s.blockQuic,onChanged:locked?null:(v)=>change(()=>s.blockQuic=v)),
      if(kDebugMode) OutlinedButton(onPressed:showCoreLog,child:Text(tr('Журнал VPN','VPN log'))),
    ]),section(tr('Подключение','Connection'),[SwitchListTile(contentPadding:EdgeInsets.zero,title:Text(tr('Быстрейший сервер портала II','Fastest Portal II server')),subtitle:Text(tr('HTTP URL-test по всем профилям, кроме назначенного порталу I','HTTP URL test via all profiles except the one assigned to Portal I')),value:s.auto,onChanged:locked?null:(v)=>change(()=>s.auto=v)),SwitchListTile(contentPadding:EdgeInsets.zero,title:Text(tr('Запуск при загрузке Android','Start at Android boot')),subtitle:Text(tr('Применяется при следующем подключении; зависит от Android и ядра','Applies on next connection; depends on Android and core')),value:s.boot,onChanged:locked?null:(v)=>change(()=>s.boot=v)),OutlinedButton(onPressed:()=>action(()async{await vpn.requestAddQuickSettingsTile();}),child:Text(tr('Добавить руну в шторку','Add quick settings rune'))),OutlinedButton(onPressed:()=>action(()async{await vpn.openVpnSettings();}),child:Text(tr('Always-on VPN / системная защита','Always-on VPN / system protection'))),Text(tr('Блокировка без VPN настраивается в Android. Не включайте до проверки всех маршрутов.','VPN lockdown is configured in Android. Do not enable until routes are verified.'))]),section(tr('Портал II · маскировка (эксперимент)','Portal II · obfuscation (experimental)'),[SwitchListTile(contentPadding:EdgeInsets.zero,title:Text('Shadowsocks UDP relay'),subtitle:Text(tr('Требуется отдельный совместимый сервер. Не является AmneziaWG.','Requires a separate compatible server. Not AmneziaWG.')),value:s.relay,onChanged:locked?null:(v)=>change(()=>s.relay=v)),field(tr('Адрес relay','Relay host'),s.relayHost,(v)=>s.relayHost=v),field(tr('Порт relay','Relay port'),'${s.relayPort}',(v)=>s.relayPort=int.tryParse(v)??0),field(tr('Метод relay','Relay method'),s.relayMethod,(v)=>s.relayMethod=v),field(tr('Пароль relay','Relay password'),s.relayPassword,(v)=>s.relayPassword=v,secret:true),FilledButton(onPressed:locked?null:()=>action(save),child:Text(tr('Сохранить','Save')))]),section(tr('О проекте','About'),[if(kDebugMode) OutlinedButton(onPressed:showCoreLog,child:Text(tr('Журнал VPN (диагностика)','VPN log (diagnostics)'))),Text(tr('Twin Realms 0.1.4\nFlutter · sing-box 1.14 · GPL-3.0\nРанняя тестовая версия. Не используйте для критичных соединений до проверки DNS и маршрутов.','Twin Realms 0.1.4\nFlutter · sing-box 1.14 · GPL-3.0\nEarly test version. Do not use for critical connections until DNS and routes are verified.'))])]);
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('TWIN REALMS',style:TextStyle(fontFamily:'serif',fontWeight:FontWeight.w700,letterSpacing:2.2,fontSize:20)),leading:const Icon(Icons.auto_awesome,color:violet),centerTitle:true,actions:[Padding(padding:const EdgeInsets.only(right:16),child:Center(child:Text('0.1.4',style:const TextStyle(color:muted,fontSize:11))))]),
    body:SafeArea(child:TweenAnimationBuilder<double>(key:ValueKey(tab),tween:Tween<double>(begin:0,end:1),duration:motion(const Duration(milliseconds:320)),curve:Curves.easeOutCubic,builder:(context,value,child)=>Opacity(opacity:value,child:Transform.translate(offset:Offset(0,12*(1-value)),child:child)),child:ListView(key:ValueKey(tab),padding:const EdgeInsets.fromLTRB(16,6,16,24),children:[if(problem!=null)Card(child:Padding(padding:const EdgeInsets.all(12),child:Text(problem!,style:TextStyle(color:Theme.of(context).colorScheme.error)))),if(locked&&tab!=0)Padding(padding:const EdgeInsets.all(8),child:Text(tr('Отключите VPN, чтобы изменить маршруты и профили.','Disconnect VPN to change routes and profiles.'))),switch(tab){0=>home(),1=>grimoire(),2=>rules(),_=>settings()}]))),
    bottomNavigationBar:NavigationBar(selectedIndex:tab,onDestinationSelected:goTo,destinations:[NavigationDestination(icon:const Icon(Icons.blur_circular),selectedIcon:const Icon(Icons.shield),label:tr('Главная','Home')),NavigationDestination(icon:const Icon(Icons.key_outlined),selectedIcon:const Icon(Icons.vpn_key),label:tr('Ключи','Keys')),NavigationDestination(icon:const Icon(Icons.alt_route),label:tr('Правила','Rules')),NavigationDestination(icon:const Icon(Icons.settings_outlined),selectedIcon:const Icon(Icons.settings),label:tr('Настройки','Settings'))]));

}
class RuneScanner extends StatefulWidget {const RuneScanner({super.key});@override State<RuneScanner> createState()=>_RuneScannerState();}
class _RuneScannerState extends State<RuneScanner>{bool found=false;@override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(tr('Сканировать руну WireGuard','Scan WireGuard rune'))),body:MobileScanner(onDetect:(capture){if(found)return;for(final b in capture.barcodes){final text=b.rawValue;if(text!=null){found=true;Navigator.pop(context,text);break;}}}));}
// Two rotating, intersecting realms. Only animates while visible and active.
class TwinPortal extends StatefulWidget {
  final bool active,working;
  final VoidCallback? onTap;
  const TwinPortal({super.key,required this.active,required this.working,this.onTap});
  @override State<TwinPortal> createState()=>_TwinPortalState();
}
class _TwinPortalState extends State<TwinPortal> with SingleTickerProviderStateMixin {
  late final AnimationController orbit=AnimationController(vsync:this,duration:const Duration(seconds:12));
  bool reduced=false;
  void sync(){final play=!reduced&&(widget.active||widget.working);if(play&&!orbit.isAnimating){orbit.repeat();}else if(!play&&orbit.isAnimating){orbit.stop();}}
  @override void didChangeDependencies(){super.didChangeDependencies();reduced=MediaQuery.of(context).disableAnimations;sync();}
  @override void didUpdateWidget(covariant TwinPortal oldWidget){super.didUpdateWidget(oldWidget);sync();}
  @override void dispose(){orbit.dispose();super.dispose();}
  @override Widget build(BuildContext context){
    final duration=reduced?Duration.zero:const Duration(milliseconds:450);
    final Widget symbol=widget.working
        ? (reduced?const Icon(Icons.hourglass_top,key:ValueKey('busy'),size:34):const SizedBox(key:ValueKey('busy'),width:34,height:34,child:CircularProgressIndicator(strokeWidth:2)))
        : Icon(widget.active?Icons.shield:Icons.power_settings_new,key:ValueKey(widget.active),color:widget.active?emerald:Colors.white70,size:44);
    final center= SizedBox(width:254,height:218,child:Center(child:AnimatedScale(
      scale:widget.working ? .90 : 1.0,duration:duration,
      child:AnimatedSwitcher(duration:duration,transitionBuilder:(child,animation)=>ScaleTransition(scale:animation,child:FadeTransition(opacity:animation,child:child)),child:symbol),
    )));
    return Semantics(button:true,label:widget.active?tr('Отключить VPN','Disconnect VPN'):tr('Подключить VPN','Connect VPN'),
      child:Material(color:Colors.transparent,child:InkWell(customBorder:const CircleBorder(),onTap:widget.onTap,
        child:TweenAnimationBuilder<double>(tween:Tween<double>(begin:0,end:widget.active?1.0:0.0),duration:duration,curve:Curves.easeInOut,
          builder:(context,level,child)=>CustomPaint(painter:TwinPortalPainter(orbit,level,widget.working),child:child),child:center))));
  }
}
class TwinPortalPainter extends CustomPainter {
  final Animation<double> orbit;final double level;final bool working;
  TwinPortalPainter(this.orbit,this.level,this.working):super(repaint:orbit);
  @override void paint(Canvas canvas,Size size){
    final center=size.center(Offset.zero);final scale=math.min(size.width/254,size.height/218);
    canvas.save();canvas.translate(center.dx,center.dy);canvas.scale(scale);
    final angle=orbit.value*2*math.pi;
    final intensity=working?math.max(level,.55):level;
    final p=Paint()..style=PaintingStyle.stroke..strokeCap=StrokeCap.round;
    for(int side=0;side<2;side++){
      final x=side==0?-38.0:38.0;final color=side==0?emerald:violet;final direction=side==0?1.0:-1.0;
      final c=Offset(x,0);final rect=Rect.fromCircle(center:c,radius:76);
      canvas.drawCircle(c,80,Paint()..shader=RadialGradient(colors:[color.withOpacity(.05+.18*intensity),color.withOpacity(.06*intensity),Colors.transparent]).createShader(Rect.fromCircle(center:c,radius:84)));
      p..strokeWidth=1..color=color.withOpacity(.25+.35*intensity);canvas.drawCircle(c,76,p);canvas.drawCircle(c,63,p);
      p..strokeWidth=3..color=color.withOpacity(.34+.6*intensity);canvas.drawArc(rect,direction*angle+side*math.pi,1.3,false,p);canvas.drawArc(rect,direction*angle+math.pi+side*math.pi,.65,false,p);
      for(int i=0;i<16;i++){
        final a=i*math.pi/8+angle*direction;final v=Offset(math.cos(a),math.sin(a));
        p..strokeWidth=(i%4==0?2.0:1.0)..color=color.withOpacity(.30+.55*intensity);
        canvas.drawLine(c+v*67.0,c+v*(i%4==0?73.0:70.0),p);
      }
      for(int i=0;i<6;i++){
        final a=angle*direction+i*math.pi/3;final dot=c+Offset(math.cos(a),math.sin(a))*87.0;
        canvas.drawCircle(dot,i%2==0?2.0:1.0,Paint()..color=color.withOpacity(.2+.65*intensity));
      }
    }
    final core=Paint()..color=ink.withOpacity(.94);canvas.drawCircle(Offset.zero,36,core);
    p..strokeWidth=1.5..color=Color.lerp(muted,emerald,level)!;canvas.drawCircle(Offset.zero,36,p);
    canvas.restore();
  }
  @override bool shouldRepaint(covariant TwinPortalPainter oldDelegate)=>oldDelegate.level!=level||oldDelegate.working!=working||oldDelegate.orbit!=orbit;
}

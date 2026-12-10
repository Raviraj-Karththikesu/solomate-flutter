import 'dart:async';
import 'package:solomate_flutter/core/localization/app_language.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:google_navigation_flutter/google_navigation_flutter.dart' as nav;
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'dart:convert';
import 'dart:math' as math;
import '../infrastructure/connect_me_api_repository.dart';
import '../../../core/theme/solo_colors.dart';
import 'package:solomate_flutter/core/location/location_access.dart';

Future<Position> _currentFix() async {
  if (!kIsWeb) {
    // Asks the standard way and offers Settings when blocked or off.
    await LocationAccessGuide.ensure(
      purpose: 'set a meeting point',
      interactive: true,
    );
    if (!await Geolocator.isLocationServiceEnabled()) throw StateError('Location disabled');
    var permission = await Geolocator.checkPermission();
    if (permission != LocationPermission.always && permission != LocationPermission.whileInUse) {
      throw StateError('Location permission denied');
    }
  }
  final p = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(
    accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)));
  if (!p.latitude.isFinite || !p.longitude.isFinite || !p.accuracy.isFinite || p.accuracy < 0) {
    throw StateError('Invalid location');
  }
  return p;
}

class _MeetingPoint {
  const _MeetingPoint(this.point, this.accuracy, this.capturedAt, this.routingAllowed, this.nativeAllowed);
  final LatLng point;
  final double accuracy;
  final DateTime capturedAt;
  final bool routingAllowed, nativeAllowed;
  static _MeetingPoint? read(Object? raw) {
    if (raw is! Map) return null;
    final lat = raw['latitude'], lng = raw['longitude'], acc = raw['accuracyMeters'];
    final captured = DateTime.tryParse(raw['capturedAtUtc']?.toString() ?? '');
    if (lat is! num || lng is! num || acc is! num || captured == null ||
        !lat.isFinite || !lng.isFinite || !acc.isFinite || lat.abs() > 90 || lng.abs() > 180 || acc < 0) return null;
    return _MeetingPoint(LatLng(lat.toDouble(), lng.toDouble()), acc.toDouble(), captured,
        raw['allowInAppRouting'] == true, raw['allowNativeNavigation'] == true);
  }
}

class NearMeMeetingsScreen extends StatefulWidget {
  const NearMeMeetingsScreen({super.key, required this.repository, required this.myUserId, this.focusTravelerId});
  final ConnectMeApiRepository repository;
  final String myUserId;
  final String? focusTravelerId;
  @override State<NearMeMeetingsScreen> createState() => _NearMeMeetingsScreenState();
}
class _NearMeMeetingsScreenState extends State<NearMeMeetingsScreen> {
  Timer? timer;
  bool busy = false, loading = true, refreshing = false;
  String? error;
  bool autoOpened = false, openingRoute = false;
  List<Map<String,dynamic>> items = [];
  bool _focused(Map<String,dynamic> m) => widget.focusTravelerId != null &&
      ((m['senderId'] == widget.myUserId && m['recipientId'] == widget.focusTravelerId) ||
       (m['recipientId'] == widget.myUserId && m['senderId'] == widget.focusTravelerId));
  bool _navigable(Map<String,dynamic> m) {
    final expiry = DateTime.tryParse(m['expiresAtUtc']?.toString() ?? '');
    return m['senderId'] == widget.myUserId && m['status'] == 'Accepted' &&
        m['id'] is String && m['otherName'] is String &&
        _MeetingPoint.read(m['meetingPoint']) != null &&
        expiry != null && expiry.isAfter(DateTime.now()) && m['senderArrived'] != true;
  }
  Future<void> _openRoute(Map<String,dynamic> m) async {
    if (!mounted || openingRoute || !_navigable(m) || ModalRoute.of(context)?.isCurrent != true) return;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    openingRoute = true;
    autoOpened = true; // Returning from navigation must not reopen it automatically.
    try {
      await Navigator.push(context, MaterialPageRoute<void>(builder: (_) =>
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android && _MeetingPoint.read(m['meetingPoint'])?.nativeAllowed == true
              ? _NativeMeetingNavigationScreen(repository: widget.repository, id: m['id'] as String, name: m['otherName'] as String)
              : _DirectRouteScreen(repository: widget.repository, id: m['id'] as String, name: m['otherName'] as String)));
    } finally {
      openingRoute = false;
      if (mounted) unawaited(refresh());
    }
  }
  void _maybeOpenRoute() {
    if (!mounted || autoOpened || openingRoute || busy || widget.focusTravelerId == null) return;
    for (final m in items) {
      if (_focused(m) && _navigable(m)) {
        unawaited(_openRoute(m));
        break;
      }
    }
  }
  @override void initState() { super.initState(); unawaited(refresh()); timer=Timer.periodic(const Duration(seconds:5), (_) => unawaited(refresh())); }
  @override void dispose() { timer?.cancel(); super.dispose(); }
  Future<void> refresh() async {
    if (busy || refreshing || openingRoute || !mounted) return;
    refreshing=true;
    try {
      final result=await widget.repository.meetings();
      if(mounted) setState(() {
        items=[...result.where(_focused), ...result.where((m)=>!_focused(m))];
        loading=false; error=null;
      });
    } catch (_) { if(mounted) setState(() { items=[]; loading=false; error='Unable to load meetings. Retry.'; }); }
    finally { refreshing=false; }
    _maybeOpenRoute();
  }
  void _notice(String text) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text))); }
  Future<void> change(String id,String action) async {
    if(busy || refreshing) return;
    setState(()=>busy=true);
    try { await widget.repository.changeMeeting(id,action); }
    catch (_) { _notice('Meeting action failed. It may have expired.'); }
    finally { if(mounted) setState(()=>busy=false); }
    await refresh();
  }
  Future<void> accept(String id, String name) async {
    if(busy || refreshing) return;
    setState(()=>busy=true);
    try {
      final proceed=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
        title: const AppText('Share your current meeting point?'),
        content: Text('$name will receive your current GPS point for 15 minutes. Only share a safe place where you are comfortable meeting. This is a fixed point, not continuous tracking. You can cancel the meeting at any time.'),
        actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const AppText('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const AppText('Get my location'))]));
      if(proceed!=true||!mounted)return;
      final fix=await _currentFix();
      if(!mounted)return;
      if(fix.accuracy>250){_notice('Location is too inaccurate. Move outdoors or use a device with better GPS.');return;}
      bool allowRouting=false;
      final confirmed=await showDialog<bool>(context:context,builder:(c)=>StatefulBuilder(builder:(c,setDialog)=>AlertDialog(
        title:const AppText('Confirm meeting point'),
        content:Column(mainAxisSize:MainAxisSize.min,children:[
          Text('Share your GPS point with $name? Reported accuracy: ±${fix.accuracy.round()} m.'),
          if(fix.accuracy>50) const Padding(padding:EdgeInsets.only(top:8),child:Text('This location may be inaccurate. Confirm only if you are comfortable meeting here.')),
          CheckboxListTile(contentPadding:EdgeInsets.zero,value:allowRouting,onChanged:(v)=>setDialog(()=>allowRouting=v==true),title:const AppText('Allow in-app road directions'),subtitle:const Text('SoloMate will share your fixed point with Google Routes or Google Navigation SDK for in-app road guidance. Your changing location is not shared through this meeting.')),
        ]),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const AppText('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const AppText('Accept & share'))])));
      if(confirmed!=true||!mounted)return;
      final lifecycle=WidgetsBinding.instance.lifecycleState;
      if(lifecycle!=null&&lifecycle!=AppLifecycleState.resumed)return;
      if(DateTime.now().difference(fix.timestamp).abs()>const Duration(seconds:55)){_notice('GPS fix expired. Tap Accept again.');return;}
      await widget.repository.acceptDirectMeeting(id,latitude:fix.latitude,longitude:fix.longitude,accuracyMeters:fix.accuracy,capturedAt:fix.timestamp,allowInAppRouting:allowRouting);
      _notice('Meeting accepted. Your shared point expires in 15 minutes.');
    } catch (_) { _notice('Could not accept. Check GPS permission and retry before the request expires.'); }
    finally { if(mounted) setState(()=>busy=false); await refresh(); }
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const AppText('Meet & Navigate'), actions:[IconButton(onPressed:busy?null:()=>unawaited(refresh()),icon:const Icon(Icons.refresh))]),
    body:SafeArea(child:ListView(padding:const EdgeInsets.all(16),children:[
      const Text('Meet at a traveler’s voluntarily shared current location. No place selection. Requests expire after 5 minutes; shared points after 15 minutes.'),
      const SizedBox(height:12),
      if (widget.focusTravelerId != null && items.any((m) => _focused(m) && m['senderId'] == widget.myUserId && m['status'] == 'Pending'))
        const Card(child: Padding(padding: EdgeInsets.all(16), child: Row(children: [
          Icon(Icons.hourglass_top), SizedBox(width:12), Expanded(child: AppText('Request sent. Waiting for the traveler to accept. Navigation opens automatically after acceptance.')),
        ]))),
      if(loading||busy) const LinearProgressIndicator(),
      if(error!=null) Text(error!),
      if(!loading&&items.isEmpty&&error==null) const Padding(padding:EdgeInsets.all(16),child:AppText('No meeting requests. Invite a traveler from Near Me.')),
      for(final m in items) _card(m),
    ])));
  Widget _card(Map<String,dynamic> m) {
    final id=m['id'] as String;
    final incoming=m['recipientId']==widget.myUserId;
    final status=m['status'] as String;
    final name=m['otherName'] as String;
    final point=_MeetingPoint.read(m['meetingPoint']);
    final ownArrived=m[incoming?'recipientArrived':'senderArrived']==true;
    final peerArrived=m[incoming?'senderArrived':'recipientArrived']==true;
    return Card(margin:const EdgeInsets.only(bottom:12),child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(name,style:Theme.of(context).textTheme.titleLarge),
      Text('$status · ${incoming?'Incoming':'Outgoing'}'),
      const SizedBox(height:8),
      if(status=='Pending') Text(incoming?'They would like to meet at your current location.':'Waiting for traveler to share a meeting point.'),
      if(status=='Accepted'&&point!=null)...[
        Text(incoming?'Your shared meeting point · GPS ±${point.accuracy.round()} m':'Traveler’s shared meeting point · GPS ±${point.accuracy.round()} m'),
        Text('You: ${ownArrived?'Arrived':'Not arrived'} · Traveler: ${peerArrived?'Arrived':'Not arrived'}'),
        const SizedBox(height:8),
        if(!incoming) FilledButton.icon(onPressed:busy||!_navigable(m)?null:() async {
          await _openRoute(m);
        },icon:const Icon(Icons.navigation),label:const AppText('Navigate to traveler')),
      ],
      Wrap(spacing:8,children:[
        if(status=='Pending'&&incoming) FilledButton(onPressed:busy?null:()=>unawaited(accept(id,name)),child:const AppText('Accept & share location')),
        if(status=='Pending'&&incoming) OutlinedButton(onPressed:busy?null:()=>unawaited(change(id,'decline')),child:const AppText('Decline')),
        if(status=='Pending'||status=='Accepted') OutlinedButton(onPressed:busy?null:()=>unawaited(change(id,'cancel')),child:const AppText('Cancel meeting')),
        if(status=='Accepted'&&!ownArrived) OutlinedButton(onPressed:busy?null:()=>unawaited(change(id,'arrive')),child:const AppText('I have arrived')),
      ]),
    ])));
  }
}


// Google encoded polyline, precision 5. No invented straight-line route fallback.
List<LatLng> _decodeLine(Object? raw) {
  if (raw is! String || raw.isEmpty || raw.length > 500000) {
    throw const FormatException('Missing route geometry');
  }
  final encoded = raw;
  var i = 0, lat = 0, lng = 0;
  int read() {
    var shift = 0, value = 0;
    while (true) {
      if (i >= encoded.length || shift > 30) throw const FormatException('Invalid route geometry');
      final b = encoded.codeUnitAt(i++) - 63;
      if (b < 0 || b > 63) throw const FormatException('Invalid route geometry');
      value |= (b & 31) << shift;
      if (b < 32) break;
      shift += 5;
    }
    return (value & 1) != 0 ? ~(value >> 1) : value >> 1;
  }
  final points = <LatLng>[];
  while (i < encoded.length) {
    lat += read(); lng += read();
    if (lat.abs() > 9000000 || lng.abs() > 18000000) throw const FormatException('Invalid route point');
    points.add(LatLng(lat / 100000, lng / 100000));
  }
  if (points.isEmpty) throw const FormatException('Empty route');
  return points;
}

int _duration(Object? raw) {
  if (raw == null) return 0;
  final text = raw.toString();
  if (!text.endsWith('s')) throw const FormatException('Invalid duration');
  final seconds = double.parse(text.substring(0, text.length - 1));
  if (!seconds.isFinite || seconds < 0 || seconds > 864000) throw const FormatException('Invalid duration');
  return seconds.ceil();
}
int _meters(Object? raw) {
  final n = raw ?? 0;
  if (n is! num || !n.isFinite || n < 0 || n > 10000000) throw const FormatException('Invalid distance');
  return n.round();
}
String _distanceText(num meters) => meters < 1000 ? '${meters.round()} m' : '${(meters / 1000).toStringAsFixed(1)} km';
String _timeText(int seconds) => seconds < 60 ? '< 1 min' : '${(seconds / 60).ceil()} min';

class _RouteStep {
  const _RouteStep(this.instruction, this.maneuver, this.meters, this.seconds, this.points);
  final String instruction, maneuver;
  final int meters, seconds;
  final List<LatLng> points;
  factory _RouteStep.read(Map raw) {
    final nav = raw['navigationInstruction'];
    final instruction = nav is Map ? nav['instructions']?.toString() : null;
    final maneuver = nav is Map ? nav['maneuver']?.toString() : null;
    return _RouteStep(instruction?.isNotEmpty == true ? instruction! : 'Continue along the marked route',
      maneuver ?? '', _meters(raw['distanceMeters']), _duration(raw['staticDuration']),
      _decodeLine((raw['polyline'] as Map)['encodedPolyline']));
  }
  IconData get icon {
    if (maneuver.contains('U_TURN')) return maneuver.contains('RIGHT') ? Icons.u_turn_right : Icons.u_turn_left;
    if (maneuver.contains('LEFT')) return Icons.turn_left;
    if (maneuver.contains('RIGHT')) return Icons.turn_right;
    return Icons.straight;
  }
}
class _RoadRoute {
  const _RoadRoute(this.points, this.steps, this.meters, this.seconds);
  final List<LatLng> points;
  final List<_RouteStep> steps;
  final int meters, seconds;
  factory _RoadRoute.read(Map<String,dynamic> data) {
    final route = data['route'] as Map;
    final steps = <_RouteStep>[];
    for (final leg in route['legs'] as List) {
      for (final step in (leg as Map)['steps'] as List) {
        if (steps.length >= 3000) throw const FormatException('Route too large');
        steps.add(_RouteStep.read(step as Map));
      }
    }
    if (steps.isEmpty || route['duration'] == null) throw const FormatException('No instructions');
    return _RoadRoute(_decodeLine((route['polyline'] as Map)['encodedPolyline']), steps,
      _meters(route['distanceMeters']), _duration(route['duration']));
  }
}

// Approximate projection onto the current step, not a road-network map matcher.
// Used only for walking assistance with reliable GPS, never as a safety decision.
class _StepPosition {
  const _StepPosition(this.offset, this.remaining);
  final double offset, remaining;
}
_StepPosition _projectStep(LatLng p, List<LatLng> points) {
  if (points.length == 1) {
    final d = Geolocator.distanceBetween(p.latitude,p.longitude,points.first.latitude,points.first.longitude);
    return _StepPosition(d,0);
  }
  final scale = math.cos(p.latitude * math.pi / 180) * 111195;
  double x(LatLng q) => (q.longitude - p.longitude) * scale;
  double y(LatLng q) => (q.latitude - p.latitude) * 111195;
  double best = double.infinity, bestAlong = 0, total = 0;
  for (var i=1; i<points.length; i++) {
    final a=points[i-1], b=points[i];
    final ax=x(a), ay=y(a), dx=x(b)-ax, dy=y(b)-ay;
    final length2=dx*dx+dy*dy;
    final length=math.sqrt(length2);
    final t=length2==0 ? 0.0 : (-(ax*dx+ay*dy)/length2).clamp(0.0,1.0).toDouble();
    final d=math.sqrt(math.pow(ax+t*dx,2)+math.pow(ay+t*dy,2));
    if(d<best){best=d;bestAlong=total+t*length;}
    total+=length;
  }
  return _StepPosition(best,math.max(0.0,total-bestAlong));
}

class _DirectRouteScreen extends StatefulWidget {
  const _DirectRouteScreen({required this.repository,required this.id,required this.name});
  final ConnectMeApiRepository repository;
  final String id,name;
  @override State<_DirectRouteScreen> createState()=>_DirectRouteScreenState();
}
class _DirectRouteScreenState extends State<_DirectRouteScreen> with WidgetsBindingObserver {
  _MeetingPoint? destination;
  DateTime? expiresAt, verifiedAt, lastRouteRequest;
  Position? own;
  Timer? timer;
  StreamSubscription<Position>? gps;
  GoogleMapController? map;
  _RoadRoute? road;
  bool checking=false, starting=false, following=false, foreground=true, attempted=false;
  bool requesting=false, consent=false, guidance=false, followCamera=false, offRoute=false, arrived=false;
  int generation=0, stepIndex=0, nearEndFixes=0, offRouteFixes=0;
  double? stepRemaining;
  String? message, routeError;
  String travelMode='WALK';
  bool get _valid => foreground && destination!=null && expiresAt!=null && expiresAt!.isAfter(DateTime.now()) && verifiedAt!=null && DateTime.now().difference(verifiedAt!)<const Duration(seconds:12);
  bool get _canRoute => _valid && destination?.routingAllowed==true && following;
  @override void initState(){super.initState();WidgetsBinding.instance.addObserver(this);unawaited(check());timer=Timer.periodic(const Duration(seconds:3),(_)=>unawaited(check()));}
  @override void dispose(){WidgetsBinding.instance.removeObserver(this);generation++;timer?.cancel();gps?.cancel();super.dispose();}
  @override void didChangeAppLifecycleState(AppLifecycleState state){
    foreground=state==AppLifecycleState.resumed;
    if(!foreground){stop('Navigation paused. Resume to check the meeting.');}else{unawaited(check());}
  }
  void _clearRoute(){road=null;guidance=false;offRoute=false;stepIndex=0;stepRemaining=null;nearEndFixes=0;offRouteFixes=0;followCamera=false;}
  void stop(String reason){generation++;gps?.cancel();gps=null;if(mounted)setState((){following=false;own=null;destination=null;expiresAt=null;verifiedAt=null;attempted=false;map=null;requesting=false;starting=false;consent=false;_clearRoute();routeError=null;message=reason;});}
  Future<void> check() async {
    if(!mounted||!foreground)return;
    if(expiresAt!=null&&!expiresAt!.isAfter(DateTime.now())){stop('Meeting point expired. Request a new point.');}
    if(checking)return;
    checking=true;
    final token=generation;
    try {
      final all=await widget.repository.meetings().timeout(const Duration(seconds:8));
      if(!mounted||!foreground||token!=generation)return;
      Map<String,dynamic>? meeting;
      for(final m in all){if(m['id']==widget.id&&m['status']=='Accepted'){meeting=m;break;}}
      final point=_MeetingPoint.read(meeting?['meetingPoint']);
      final expiry=DateTime.tryParse(meeting?['expiresAtUtc']?.toString()??'');
      if(point==null||expiry==null||!expiry.isAfter(DateTime.now())){stop('Meeting cancelled, expired or no longer available.');return;}
      final previous=destination;
      if(previous!=null&&(previous.point!=point.point||previous.routingAllowed!=point.routingAllowed)){
        stop('Meeting point changed. Request directions again.');return;
      }
      setState((){destination=point;expiresAt=expiry;verifiedAt=DateTime.now();arrived=meeting?['senderArrived']==true;if(arrived){guidance=false;followCamera=false;}});
      if(!attempted&&!following&&!starting&&own==null)unawaited(start());
    }catch(_){if(mounted&&token==generation)stop('Meeting status unavailable. Navigation stopped.');}finally{checking=false;}
  }
  Future<void> start() async {
    if(!_valid||starting||following)return;
    final token=generation;
    setState((){starting=true;attempted=true;});
    try {
      final p=await _currentFix();
      if(!mounted||token!=generation||!_valid)return;
      setState((){own=p;following=true;message=null;});
      await gps?.cancel();
      if(!mounted||token!=generation||!_valid)return;
      gps=Geolocator.getPositionStream(locationSettings:const LocationSettings(accuracy:LocationAccuracy.high,distanceFilter:3)).listen((p){
        if(!mounted||token!=generation||!_valid||!following)return;
        if(!p.latitude.isFinite||!p.longitude.isFinite||!p.accuracy.isFinite||p.accuracy<0)return;
        setState((){own=p;_progress(p);});
        if(followCamera)unawaited(_center());
      },onError:(Object e){if(mounted&&token==generation){gps?.cancel();gps=null;setState((){following=false;own=null;guidance=false;message='GPS unavailable. Retry when ready.';});}});
      await fit();
    }catch(_){if(mounted&&token==generation)setState(()=>message='Could not get your GPS position. Check location permissions.');}
    finally{if(mounted&&token==generation)setState(()=>starting=false);}
  }
  void _progress(Position p){
    final r=road;
    if(!guidance||r==null||travelMode!='WALK'||arrived)return;
    if(p.accuracy>20||DateTime.now().difference(p.timestamp).abs()>const Duration(seconds:20)){
      stepRemaining=null;nearEndFixes=0;offRouteFixes=0;return;
    }
    final loc=LatLng(p.latitude,p.longitude);
    final step=r.steps[stepIndex];
    final pos=_projectStep(loc,step.points);
    stepRemaining=pos.remaining;
    // Require two successive fixes, and never skip multiple turns.
    if(pos.offset>math.max(45.0,p.accuracy*2)){offRouteFixes++;nearEndFixes=0;if(offRouteFixes>=2)offRoute=true;return;}
    offRouteFixes=0;offRoute=false;
    final end=step.points.last;
    final endDistance=Geolocator.distanceBetween(p.latitude,p.longitude,end.latitude,end.longitude);
    if(pos.remaining<=12&&endDistance<=math.max(12.0,p.accuracy)){
      nearEndFixes++;
      if(nearEndFixes>=2&&stepIndex<r.steps.length-1){stepIndex++;nearEndFixes=0;stepRemaining=null;}
    } else {nearEndFixes=0;}
  }
  Future<void> _center() async {
    final p=own,c=map;
    if(p==null||c==null)return;
    try{await c.animateCamera(CameraUpdate.newLatLngZoom(LatLng(p.latitude,p.longitude),18));}catch(_){}
  }
  Future<void> fit() async {
    final d=destination,p=own,c=map;
    if(d==null||c==null)return;
    try{
      final points=[d.point,if(p!=null)LatLng(p.latitude,p.longitude),...?road?.points];
      var minLat=points.first.latitude,maxLat=minLat,minLng=points.first.longitude,maxLng=minLng;
      for(final q in points){minLat=math.min(minLat,q.latitude);maxLat=math.max(maxLat,q.latitude);minLng=math.min(minLng,q.longitude);maxLng=math.max(maxLng,q.longitude);}
      if(maxLat-minLat<0.0005&&maxLng-minLng<0.0005){await c.animateCamera(CameraUpdate.newLatLngZoom(d.point,17));return;}
      await c.animateCamera(CameraUpdate.newLatLngBounds(LatLngBounds(southwest:LatLng(minLat,minLng),northeast:LatLng(maxLat,maxLng)),48));
    }catch(_){/* Map not ready. */}
  }
  Future<void> requestRoute() async {
    if(!_canRoute||requesting||arrived)return;
    if(lastRouteRequest!=null&&DateTime.now().difference(lastRouteRequest!)<const Duration(seconds:20)){
      setState(()=>routeError='Wait 20 seconds between route requests.');return;
    }
    if(!consent){
      final agreed=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const AppText('Calculate road directions?'),content:const Text('SoloMate will send your current GPS point and the traveler’s approved fixed meeting point to Google Routes. Directions may be inaccurate. Use safe roads and obey local rules.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const AppText('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const AppText('Calculate route'))]));
      if(!mounted||agreed!=true||!_canRoute)return;
      consent=true;
    }
    final token=generation, mode=travelMode;
    setState((){requesting=true;routeError=null;_clearRoute();});
    try{
      // Refresh the origin: stationary GPS streams may not emit a recent fix.
      final p=await _currentFix();
      if(!mounted||token!=generation||!_valid||destination?.routingAllowed!=true)return;
      if(p.accuracy>250||DateTime.now().difference(p.timestamp).abs()>const Duration(seconds:55))throw StateError('GPS accuracy');
      setState(()=>own=p);
      lastRouteRequest=DateTime.now();
      final raw=await widget.repository.meetingRoadRoute(widget.id,latitude:p.latitude,longitude:p.longitude,accuracyMeters:p.accuracy,capturedAt:p.timestamp,travelMode:mode).timeout(const Duration(seconds:65));
      if(!mounted||token!=generation||!_valid||mode!=travelMode||destination?.routingAllowed!=true)return;
      final r=_RoadRoute.read(raw);
      setState(()=>road=r);
      await fit();
    }catch(_){if(mounted&&token==generation)setState(()=>routeError='Road route unavailable. Check GPS, Google Routes configuration, meeting permission or try a different travel mode.');}
    finally{if(mounted&&token==generation)setState(()=>requesting=false);}
  }
  Future<void> markArrived() async {
    if(!_valid||arrived)return;
    final yes=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const AppText('Confirm arrival'),content:const AppText('Have you reached the agreed meeting point? This shares your arrival status with the traveler.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const AppText('Not yet')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const AppText('I have arrived'))]));
    if(!mounted||yes!=true||!_valid)return;
    try{await widget.repository.changeMeeting(widget.id,'arrive');if(mounted&&_valid)setState((){arrived=true;guidance=false;followCamera=false;});}
    catch(_){if(mounted)setState(()=>routeError='Could not confirm arrival. Check the meeting status.');}
  }
  @override
  Widget build(BuildContext context) {
    final d = destination, p = own, r = road;
    final active = _valid && d != null;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final distance = active && d != null && p != null
        ? Geolocator.distanceBetween(p.latitude, p.longitude, d.point.latitude, d.point.longitude)
        : null;
    final step = r == null ? null : r.steps[stepIndex];
    final estimatedMeters = r == null ? null : !guidance ? r.meters :
        r.steps.skip(stepIndex + 1).fold<int>(0, (a,b) => a+b.meters) + (stepRemaining ?? step!.meters).round();
    final estimatedSeconds = r == null ? null : !guidance || step == null ? r.seconds :
        r.steps.skip(stepIndex + 1).fold<int>(0, (a,b) => a+b.seconds) +
        (step.seconds * (stepRemaining == null || step.meters == 0 ? 1.0 : (stepRemaining! / step.meters).clamp(0.0,1.0))).ceil();
    final gpsUncertain = p == null || p.accuracy > 20 ||
        DateTime.now().difference(p.timestamp).abs() > const Duration(seconds: 20);
    final lowAccuracy = d != null && (d.accuracy > 50 || (p != null && p.accuracy > 50));
    return Scaffold(
      appBar: AppBar(
        title: const AppText('Meet & Navigate'),
        actions: [IconButton(tooltip: 'Check meeting', onPressed: () => unawaited(check()), icon: const Icon(Icons.refresh))],
      ),
      body: SafeArea(child: !active || d == null
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.location_off_outlined, size: 42, color: colors.primary),
              const SizedBox(height: 12),
              Text(message ?? 'Checking meeting permission…', textAlign: TextAlign.center),
              TextButton.icon(onPressed: () => unawaited(check()), icon: const Icon(Icons.refresh), label: const AppText('Check again')),
            ])))
          : LayoutBuilder(builder: (context, constraints) {
            final wide = constraints.maxWidth >= 900;
            final compact = constraints.maxHeight < 500;
            final mapView = Column(children: [
              if (r != null && step != null)
                Container(
                  width: double.infinity,
                  color: colors.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(children: [
                    Icon(step.icon, size: 36, color: colors.onPrimary),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(offRoute ? 'Possible off-route' : guidance && gpsUncertain ? 'Waiting for accurate GPS' : stepRemaining != null && guidance ? _distanceText(stepRemaining!) : guidance ? 'Current step' : 'Route preview', style: theme.textTheme.titleMedium?.copyWith(color: colors.onPrimary, fontWeight: FontWeight.bold)),
                      Text(step.instruction, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyLarge?.copyWith(color: colors.onPrimary)),
                      Text('Step ${stepIndex + 1} of ${r.steps.length}${!guidance ? ' · ${_distanceText(step.meters)}' : ''}', style: theme.textTheme.labelMedium?.copyWith(color: colors.onPrimary)),
                    ])),
                  ]),
                ),
              Expanded(child: GoogleMap(
                initialCameraPosition: CameraPosition(target: d.point, zoom: 16),
                onMapCreated: (c) { map = c; unawaited(fit()); },
                myLocationEnabled: false, myLocationButtonEnabled: false, mapToolbarEnabled: false,
                markers: {
                  Marker(markerId: const MarkerId('destination'), position: d.point, icon: _greenMarker, infoWindow: InfoWindow(title: widget.name, snippet: 'Shared meeting point')),
                  if (p != null) Marker(markerId: const MarkerId('own'), position: LatLng(p.latitude,p.longitude), icon: _blueMarker, infoWindow: const InfoWindow(title: 'You')),
                },
                polylines: {if (r != null) Polyline(polylineId: const PolylineId('road'), points: r.points, color: const Color(0xff1976d2), width: 6)},
                circles: {
                  Circle(circleId: const CircleId('destination_accuracy'), center: d.point, radius: d.accuracy.clamp(5,250).toDouble(), fillColor: Colors.green.withAlpha(35), strokeColor: Colors.green, strokeWidth: 1),
                  if (p != null) Circle(circleId: const CircleId('own_accuracy'), center: LatLng(p.latitude,p.longitude), radius: p.accuracy.clamp(5,10000).toDouble(), fillColor: Colors.blue.withAlpha(40), strokeColor: Colors.blue, strokeWidth: 1),
                },
              )),
            ]);
            final panel = Material(
              color: colors.surface,
              elevation: 4,
              child: Column(children: [
                Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(16,12,16,8), children: [
                  Row(children: [
                    CircleAvatar(backgroundColor: colors.primaryContainer, foregroundColor: colors.onPrimaryContainer, child: const Icon(Icons.location_on_outlined)),
                    const SizedBox(width: 10),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(widget.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                      const AppText('Confirmed fixed meeting point'),
                    ])),
                  ]),
                  const SizedBox(height: 10),
                  if (r != null)
                    Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: colors.primaryContainer, borderRadius: BorderRadius.circular(16)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: _navMetric(context, Icons.schedule, _timeText(estimatedSeconds!), guidance ? 'Est. remaining' : 'Est. duration')),
                        const SizedBox(width: 8),
                        Expanded(child: _navMetric(context, Icons.route, _distanceText(estimatedMeters!), guidance ? 'Est. remaining' : 'Road distance')),
                      ]),
                      const SizedBox(height: 6),
                      Text(guidance ? 'Approximate progress · not live traffic' : 'Route estimate · Google Routes', style: theme.textTheme.bodySmall),
                    ]))
                  else if (distance != null) Text('About ${_distanceText(distance)} away · straight-line estimate', style: theme.textTheme.titleMedium),
                  if (starting || requesting) const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: LinearProgressIndicator()),
                  if (!following && !starting) OutlinedButton(onPressed: () => unawaited(start()), child: const AppText('Retry GPS')),
                  if (!d.routingAllowed) const Text('The traveler has not permitted in-app routing. Cancel and request a new meeting with permission.'),
                  if (d.routingAllowed && !arrived) ...[
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 4, children: [
                      for (final mode in const ['WALK','DRIVE','BICYCLE'])
                        ChoiceChip(label: Text(mode == 'WALK' ? 'Walking' : mode == 'DRIVE' ? 'Driving' : 'Cycling'),
                          avatar: Icon(mode == 'WALK' ? Icons.directions_walk : mode == 'DRIVE' ? Icons.directions_car : Icons.directions_bike, size: 18),
                          selected: travelMode == mode,
                          onSelected: requesting || guidance ? null : (selected) { if (selected && mode != travelMode) setState(() { travelMode = mode; _clearRoute(); routeError = null; }); }),
                    ]),
                    if (travelMode != 'DRIVE') const Text('Walking and cycling routes are in beta and may lack clear sidewalks, pedestrian or cycling paths.'),
                    if (travelMode != 'WALK') const Text('Route preview and written steps only. Review when safely stopped; do not interact while driving or cycling.'),
                    if (r != null && travelMode == 'WALK') const Text('Experimental GPS-assisted walking directions. Follow signs and safe paths.'),
                    if (offRoute) const Text('You may be off the current step. Stop safely and recalculate.'),
                    if (guidance && gpsUncertain) const Text('GPS is not accurate or fresh enough to advance steps automatically.'),
                  ],
                  if (lowAccuracy) AppText('GPS accuracy is low. Confirm the location before traveling.', style: TextStyle(color: colors.error)),
                  Text('Meeting GPS ±${d.accuracy.round()} m${p == null ? '' : ' · Your GPS ±${p.accuracy.round()} m'}', style: theme.textTheme.bodySmall),
                  if (message != null) Text(message!),
                  if (routeError != null) Text(routeError!, style: TextStyle(color: colors.error)),
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    OutlinedButton.icon(onPressed: () { setState(() => followCamera = false); unawaited(fit()); }, icon: const Icon(Icons.center_focus_strong), label: const AppText('Overview')),
                    OutlinedButton.icon(onPressed: p == null ? null : () { setState(() => followCamera = true); unawaited(_center()); }, icon: const Icon(Icons.my_location), label: const AppText('Follow me')),
                    if (r != null && d.routingAllowed && !arrived) OutlinedButton.icon(onPressed: requesting || !following ? null : () => unawaited(requestRoute()), icon: const Icon(Icons.refresh), label: const AppText('Recalculate')),
                    if (guidance && r != null && stepIndex < r.steps.length - 1) OutlinedButton(onPressed: () => setState(() { stepIndex++; stepRemaining = null; nearEndFixes = 0; offRoute = false; offRouteFixes = 0; }), child: const AppText('Next step (when safe)')),
                  ]),
                  if (r != null) ExpansionTile(tilePadding: EdgeInsets.zero, title: Text('All directions (${r.steps.length})'), children: [for (var i = 0; i < r.steps.length; i++) ListTile(leading: Icon(r.steps[i].icon), title: Text(r.steps[i].instruction), subtitle: Text(_distanceText(r.steps[i].meters)), selected: i == stepIndex)]),
                ])),
                if (!compact) const Divider(height: 1),
                Padding(padding: const EdgeInsets.fromLTRB(16,6,16,8), child: Wrap(spacing: 8, runSpacing: 4, alignment: WrapAlignment.center, children: [
                  if (d.routingAllowed && !arrived && (r == null || offRoute)) FilledButton.icon(onPressed: requesting || !following ? null : () => unawaited(requestRoute()), icon: const Icon(Icons.route), label: Text(requesting ? 'Loading…' : offRoute ? 'Recalculate' : 'Get road route')),
                  if (d.routingAllowed && !arrived && r != null && travelMode == 'WALK' && !guidance && !offRoute) FilledButton.icon(onPressed: following && p != null ? () { setState(() { guidance = true; followCamera = true; _progress(p); }); unawaited(_center()); } : null, icon: const Icon(Icons.navigation), label: const AppText('Start navigation')),
                  if (guidance) OutlinedButton(onPressed: () => setState(() { guidance = false; followCamera = false; stepRemaining = null; }), child: const AppText('Stop guidance')),
                  OutlinedButton.icon(onPressed: arrived ? null : () => unawaited(markArrived()), icon: const Icon(Icons.check_circle_outline), label: Text(arrived ? 'Arrival shared' : 'I have arrived')),
                ])),
              ]),
            );
            // Keep the map mounted in one layout; rotate / resize using Flex.
            return Flex(direction: wide ? Axis.horizontal : Axis.vertical, children: [
              Expanded(flex: wide ? 6 : 5, child: mapView),
              Expanded(flex: wide ? 4 : compact ? 6 : 4, child: panel),
            ]);
          })),
    );
  }

  Widget _navMetric(BuildContext context, IconData icon, String value, String label) {
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: theme.colorScheme.onPrimaryContainer, size: 20),
      const SizedBox(height: 4),
      Text(value, style: theme.textTheme.headlineSmall?.copyWith(color: theme.colorScheme.onPrimaryContainer, fontWeight: FontWeight.bold)),
      Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onPrimaryContainer)),
    ]);
  }

}

final BitmapDescriptor _blueMarker = BitmapDescriptor.bytes(
    base64Decode(
      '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'
    ),
    width: 32, height: 44,
  );

final BitmapDescriptor _greenMarker = BitmapDescriptor.bytes(
    base64Decode(
      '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'
    ),
    width: 32, height: 44,
  );

// Native navigation is used only for explicitly approved, fixed meeting points.
// The browser keeps the existing Google Routes-based screen.
class _NativeMeetingNavigationScreen extends StatefulWidget {
  const _NativeMeetingNavigationScreen({required this.repository, required this.id, required this.name});
  final ConnectMeApiRepository repository;
  final String id, name;
  @override
  State<_NativeMeetingNavigationScreen> createState() => _NativeMeetingNavigationScreenState();
}

class _NativeMeetingNavigationScreenState extends State<_NativeMeetingNavigationScreen> with WidgetsBindingObserver {
  Timer? _timer;
  _MeetingPoint? _point;
  DateTime? _expiry, _verified;
  bool _checking = false, _foreground = true, _closed = false;
  bool _ownsSession = false, _ready = false, _running = false, _busy = false, _viewStarted = false;
  String? _error;
  nav.NavigationTravelMode _mode = nav.NavigationTravelMode.walking;
  Future<void> _operation = Future<void>.value();
  Future<void>? _shutdown;
  bool get _valid => mounted && !_closed && _foreground && _point?.nativeAllowed == true &&
      _expiry?.isAfter(DateTime.now()) == true && _verified != null &&
      DateTime.now().difference(_verified!) < const Duration(seconds: 12);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_check());
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (_point != null && !_valid) { unawaited(_stop('Meeting permission expired or connection lost.')); return; }
      unawaited(_check());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Inactive can be a permission/terms dialog. Hidden or paused must stop.
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden || state == AppLifecycleState.detached) {
      _foreground = false;
      unawaited(_stop('Navigation stopped when the app left the foreground.'));
    } else if (state == AppLifecycleState.resumed) {
      _foreground = true;
    }
  }

  Future<void> _check() async {
    if (_closed || !_foreground || _checking || !mounted) return;
    _checking = true;
    try {
      final all = await widget.repository.meetings().timeout(const Duration(seconds: 8));
      if (!mounted || _closed || !_foreground) return;
      Map<String, dynamic>? meeting;
      for (final item in all) {
        if (item['id'] == widget.id && item['status'] == 'Accepted' && item['senderArrived'] != true) { meeting = item; break; }
      }
      final point = _MeetingPoint.read(meeting?['meetingPoint']);
      final expiry = DateTime.tryParse(meeting?['expiresAtUtc']?.toString() ?? '');
      if (point == null || !point.nativeAllowed || !point.routingAllowed || expiry == null || !expiry.isAfter(DateTime.now()) ||
          (_point != null && (_point!.point != point.point || _point!.capturedAt != point.capturedAt))) {
        unawaited(_stop('Meeting cancelled, expired, changed or native navigation was not approved.'));
        return;
      }
      setState(() { _point = point; _expiry = expiry; _verified = DateTime.now(); });
    } catch (_) { if (mounted && !_closed) unawaited(_stop('Meeting status could not be verified. Navigation stopped.')); }
    finally { _checking = false; }
  }

  Future<void> _release() async {
    if (!_ownsSession) return;
    // Never release another screen's session.
    try { await nav.GoogleMapsNavigator.stopGuidance(); } catch (_) { /* cleanup still required */ }
    try { await nav.GoogleMapsNavigator.clearDestinations(); } catch (_) { /* cleanup still required */ }
    try { await nav.GoogleMapsNavigator.cleanup(); _ownsSession = false; }
    catch (_) { if (mounted) setState(() => _error = 'Could not release the navigation SDK. Close the app before starting another session.'); }
  }

  Future<void> _stop(String reason) {
    if (_shutdown != null) return _shutdown!;
    _closed = true;
    _timer?.cancel();
    if (mounted) setState(() { _running = false; _ready = false; _error = reason; });
    _shutdown = _operation.then((_) => _release(), onError: (Object _, StackTrace __) => _release());
    return _shutdown!;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _closed = true;
    _timer?.cancel();
    // Avoid setState while disposing. In-flight native operations check _valid
    // before advancing and this queued release covers late initialization.
    if (_shutdown == null) unawaited(_operation.then((_) => _release(), onError: (Object _, StackTrace __) => _release()));
    super.dispose();
  }

  Future<void> _start() async {
    if (!_valid || _busy || _ready) return;
    setState(() => _busy = true);
    _operation = _initialize();
    await _operation;
    if (mounted && !_closed) setState(() => _busy = false);
  }

  Future<void> _initialize() async {
    try {
      final fix = await _currentFix();
      if (!_valid) return;
      if (fix.accuracy > 50 || DateTime.now().difference(fix.timestamp).abs() > const Duration(seconds: 55)) {
        setState(() => _error = 'Your GPS is not accurate enough for live guidance. Move outdoors and retry.');
        return;
      }
      if (await nav.GoogleMapsNavigator.isInitialized()) {
        if (mounted && !_closed) setState(() => _error = 'Another navigation session is active. Stop it first and retry.');
        return;
      }
      if (!await nav.GoogleMapsNavigator.areTermsAccepted()) {
        if (!_valid) return;
        await nav.GoogleMapsNavigator.showTermsAndConditionsDialog('SoloMate Navigation', 'SoloMate');
        if (!await nav.GoogleMapsNavigator.areTermsAccepted()) {
          if (mounted && !_closed) setState(() => _error = 'Google navigation terms were not accepted.');
          return;
        }
      }
      if (!_valid) return;
      await nav.GoogleMapsNavigator.initializeNavigationSession(taskRemovedBehavior: nav.TaskRemovedBehavior.quitService);
      _ownsSession = true;
      if (!_valid) { await _release(); return; }
      setState(() { _ready = true; _error = null; });
    } catch (_) {
      await _release();
      if (mounted && !_closed) setState(() => _error = 'Navigation SDK unavailable. Check location permission and your existing Trip Planning navigation configuration.');
    }
  }

  void _onViewCreated(nav.GoogleNavigationViewController controller) {
    if (!_valid || !_ready || _viewStarted) return;
    _viewStarted = true;
    _operation = _operation.then((_) => _guide(controller));
  }

  Future<void> _guide(nav.GoogleNavigationViewController controller) async {
    try {
      if (!_valid) return;
      await controller.setMyLocationEnabled(true);
      if (!_valid) return;
      final point = _point!.point;
      final destinations = nav.Destinations(
        waypoints: <nav.NavigationWaypoint>[
          nav.NavigationWaypoint.withLatLngTarget(title: 'Agreed meeting point', target: nav.LatLng(latitude: point.latitude, longitude: point.longitude)),
        ],
        displayOptions: nav.NavigationDisplayOptions(showDestinationMarkers: true),
        routingOptions: nav.RoutingOptions(travelMode: _mode),
      );
      nav.NavigationRouteStatus? status;
      // SDK location can lag behind the device GPS at session start.
      for (var attempt = 0; attempt < 5; attempt++) {
        if (!_valid) return;
        status = await nav.GoogleMapsNavigator.setDestinations(destinations);
        if (status == nav.NavigationRouteStatus.statusOk) break;
        if (status != nav.NavigationRouteStatus.locationUnavailable) break;
        await Future<void>.delayed(const Duration(seconds: 2));
      }
      if (!_valid) return;
      if (status != nav.NavigationRouteStatus.statusOk) {
        unawaited(_stop('No navigation route available (${status?.name ?? 'unknown'}). Check GPS or reopen and choose another travel mode.'));
        return;
      }
      await nav.GoogleMapsNavigator.startGuidance();
      if (!_valid) return;
      await controller.setNavigationUIEnabled(true);
      if (!_valid) return;
      await controller.followMyLocation(nav.CameraPerspective.tilted);
      if (_valid) setState(() => _running = true);
    } catch (_) { if (mounted && !_closed) unawaited(_stop('Could not start live guidance. Return and retry.')); }
  }

  Future<void> _arrive() async {
    if (!_valid || !_running || _busy) return;
    final yes = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const AppText('Confirm arrival'), content: const AppText('Have you reached the agreed meeting point?'),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const AppText('Not yet')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const AppText('I have arrived'))]));
    if (yes != true || !_valid) return;
    setState(() => _busy = true);
    try {
      await widget.repository.changeMeeting(widget.id, 'arrive').timeout(const Duration(seconds: 8));
      await _stop('Arrival shared with the traveler.');
      if (mounted) Navigator.of(context).pop();
    } catch (_) { if (mounted && !_closed) setState(() { _busy = false; _error = 'Could not share arrival. Try again when safely stopped.'; }); }
  }

  @override
  Widget build(BuildContext context) {
    final mode = _mode == nav.NavigationTravelMode.walking ? 'Walking' : _mode == nav.NavigationTravelMode.driving ? 'Driving' : 'Cycling';
    return Scaffold(
      appBar: AppBar(backgroundColor: const Color(0xff00695c), foregroundColor: Colors.white, title: const AppText('SoloMate | Live Navigation')),
      body: SafeArea(child: Column(children: [
        ListTile(leading: Icon(Icons.navigation, color: SoloColors.brand),
          title: Text(widget.name, style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(_running ? '$mode guidance active · fixed meeting point' : 'Confirmed meeting point')),
        if (_ready && !_closed) ...[
          Expanded(child: nav.GoogleMapsNavigationView(onViewCreated: _onViewCreated,
            initialNavigationUIEnabledPreference: nav.NavigationUIEnabledPreference.automatic)),
          if (!_running) const LinearProgressIndicator(),
          if (_error != null) Padding(padding: const EdgeInsets.all(8), child: Text(_error!)),
          Padding(padding: const EdgeInsets.all(12), child: Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
            FilledButton(onPressed: () async { await _stop('Navigation stopped.'); if (context.mounted) Navigator.of(context).pop(); }, child: const AppText('Stop navigation')),
            OutlinedButton(onPressed: _running && !_busy ? () => unawaited(_arrive()) : null, child: const AppText('I have arrived')),
          ])),
        ] else Expanded(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (_error != null) Text(_error!, textAlign: TextAlign.center),
          if (_closed) FilledButton(onPressed: () async { await _shutdown; if (context.mounted) Navigator.of(context).pop(); }, child: const AppText('Back to meetings'))
          else if (_point == null || _busy) const Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())
          else ...[
            const Text('Start live navigation to the fixed point shared by this traveler. Google Navigation will process your current location and that point to provide road guidance. Follow local rules and confirm the meeting point if GPS is inaccurate.'),
            const SizedBox(height: 12),
            Text('Meeting point GPS ±${_point!.accuracy.round()} m'),
            if (_point!.accuracy > 50) const Text('Low destination accuracy: confirm where to meet before traveling.'),
            const SizedBox(height: 12),
            DropdownButton<nav.NavigationTravelMode>(value: _mode, items: const [
              DropdownMenuItem(value: nav.NavigationTravelMode.walking, child: AppText('Walking')),
              DropdownMenuItem(value: nav.NavigationTravelMode.driving, child: AppText('Driving')),
              DropdownMenuItem(value: nav.NavigationTravelMode.cycling, child: AppText('Cycling')),
            ], onChanged: (value) { if (value != null) setState(() => _mode = value); }),
            if (_mode != nav.NavigationTravelMode.driving) const Text('Walking and cycling guidance may not include all safe paths.'),
            const SizedBox(height: 12),
            FilledButton.icon(onPressed: _valid ? () => unawaited(_start()) : null, icon: const Icon(Icons.navigation), label: const AppText('Agree & start navigation')),
          ],
        ])))),
      ])),
    );
  }
}

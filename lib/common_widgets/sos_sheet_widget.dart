import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Emergency help during a trip: call the police (122) or the ambulance
/// (123), or send the current location to someone the user chooses.
class SosHelper {
  static const Color sosColor = Color(0xFFE53935);

  static void open({String? tripLink, String? tripSummary}) {
    Get.bottomSheet(
      _SosSheet(tripLink: tripLink, tripSummary: tripSummary),
      backgroundColor: Theme.of(Get.context!).cardColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    );
  }

  static Future<void> call(String number) async {
    final Uri uri = Uri(scheme: 'tel', path: number);
    if (!await launchUrl(uri)) {
      Get.snackbar('sos'.tr, 'sos_call_failed'.tr);
    }
  }

  static Future<Position?> _position() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 8),
      );
    } catch (_) {
      try {
        return await Geolocator.getLastKnownPosition();
      } catch (_) {
        return null;
      }
    }
  }

  static Future<void> shareLocation(
      {String? tripLink, String? tripSummary}) async {
    final Position? position = await _position();
    final List<String> lines = ['sos_share_message'.tr];
    if (position != null) {
      lines.add('${'sos_my_location'.tr}: '
          'https://maps.google.com/?q=${position.latitude},${position.longitude}');
    }
    if (tripSummary != null && tripSummary.trim().isNotEmpty) {
      lines.add(tripSummary);
    }
    if (tripLink != null && tripLink.trim().isNotEmpty) {
      lines.add('${'sos_trip_link'.tr}: $tripLink');
    }
    await Share.share(lines.join('\n'));
  }
}

class _SosSheet extends StatefulWidget {
  final String? tripLink;
  final String? tripSummary;
  const _SosSheet({this.tripLink, this.tripSummary});

  @override
  State<_SosSheet> createState() => _SosSheetState();
}

class _SosSheetState extends State<_SosSheet> {
  bool _sharing = false;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: theme.hintColor.withOpacity(.3),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: SosHelper.sosColor.withOpacity(.12),
            ),
            child: const Icon(Icons.sos_rounded,
                color: SosHelper.sosColor, size: 36),
          ),
          const SizedBox(height: 12),
          Text('sos_title'.tr,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text('sos_subtitle'.tr,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.hintColor)),
          const SizedBox(height: 20),
          _SosAction(
            icon: Icons.local_police_rounded,
            title: 'sos_call_police'.tr,
            subtitle: '122',
            onTap: () => SosHelper.call('122'),
          ),
          const SizedBox(height: 10),
          _SosAction(
            icon: Icons.local_hospital_rounded,
            title: 'sos_call_ambulance'.tr,
            subtitle: '123',
            onTap: () => SosHelper.call('123'),
          ),
          const SizedBox(height: 10),
          _SosAction(
            icon: Icons.share_location_rounded,
            title: 'sos_send_location'.tr,
            subtitle: 'sos_send_location_hint'.tr,
            loading: _sharing,
            onTap: () async {
              if (_sharing) return;
              setState(() => _sharing = true);
              try {
                await SosHelper.shareLocation(
                  tripLink: widget.tripLink,
                  tripSummary: widget.tripSummary,
                );
              } finally {
                if (mounted) setState(() => _sharing = false);
              }
            },
          ),
        ]),
      ),
    );
  }
}

class _SosAction extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool loading;
  const _SosAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Material(
      color: SosHelper.sosColor.withOpacity(.06),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            Icon(icon, color: SosHelper.sosColor, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: theme.textTheme.bodyLarge
                          ?.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.hintColor)),
                ],
              ),
            ),
            if (loading)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              Icon(Icons.chevron_right_rounded, color: theme.hintColor),
          ]),
        ),
      ),
    );
  }
}

/// Round red SOS button.
class SosButtonWidget extends StatelessWidget {
  final String? tripLink;
  final String? tripSummary;
  const SosButtonWidget({super.key, this.tripLink, this.tripSummary});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SosHelper.sosColor,
      shape: const StadiumBorder(),
      elevation: 3,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () =>
            SosHelper.open(tripLink: tripLink, tripSummary: tripSummary),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.warning_amber_rounded, color: Colors.white, size: 20),
            SizedBox(width: 6),
            Text('SOS',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15)),
          ]),
        ),
      ),
    );
  }
}

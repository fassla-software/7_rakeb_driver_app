import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:ride_sharing_user_app/features/ride/domain/models/trip_details_model.dart';
import 'package:ride_sharing_user_app/util/dimensions.dart';
import 'package:ride_sharing_user_app/util/styles.dart';

class TripExtraBadgesWidget extends StatelessWidget {
  final TripDetail tripDetail;
  const TripExtraBadgesWidget({super.key, required this.tripDetail});

  Widget _buildChip(BuildContext context, IconData icon, String label,
      {Color? color}) {
    final chipColor = color ?? Theme.of(context).primaryColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: chipColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: chipColor.withOpacity(0.35), width: 0.7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: chipColor),
          const SizedBox(width: 4),
          Text(
            label,
            style: textMedium.copyWith(
              fontSize: Dimensions.fontSizeExtraSmall,
              color: chipColor,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> chips = [];

    if (tripDetail.bagCount != null) {
      chips.add(_buildChip(
        context,
        Icons.luggage_outlined,
        '${tripDetail.bagCount} ${'bags'.tr}',
      ));
    }

    if (tripDetail.withAc != null) {
      chips.add(_buildChip(
        context,
        Icons.ac_unit,
        tripDetail.withAc! ? 'with_ac'.tr : 'without_ac'.tr,
        color: tripDetail.withAc! ? Colors.teal : Theme.of(context).hintColor,
      ));
    }

    if (tripDetail.isRoundTrip != null) {
      chips.add(_buildChip(
        context,
        tripDetail.isRoundTrip! ? Icons.sync : Icons.arrow_forward,
        tripDetail.isRoundTrip! ? 'round_trip'.tr : 'one_way'.tr,
        color: tripDetail.isRoundTrip!
            ? Colors.deepPurple
            : Theme.of(context).primaryColor,
      ));
    }

    if (tripDetail.hasIntermediateStops != null) {
      chips.add(_buildChip(
        context,
        tripDetail.hasIntermediateStops!
            ? Icons.alt_route
            : Icons.linear_scale,
        tripDetail.hasIntermediateStops! ? 'has_stops'.tr : 'direct_trip'.tr,
        color: tripDetail.hasIntermediateStops!
            ? Colors.orange.shade700
            : Colors.green.shade700,
      ));
    }

    if (chips.isEmpty) return const SizedBox();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: chips,
      ),
    );
  }
}

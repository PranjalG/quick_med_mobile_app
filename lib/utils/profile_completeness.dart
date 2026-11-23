import 'package:quick_med/services/profile_service.dart';

/// Whether the customer has finished the one-time profile setup.
///
/// Only the name decides this. The delivery address is managed from the
/// Profile screen and checked at checkout, so a missing or not-yet-synced
/// address must never send a returning user back through setup.
bool isProfileComplete(UserProfile? profile) {
  if (profile == null) return false;
  return profile.name.trim().isNotEmpty;
}

/// Whether the profile has everything needed to deliver an order.
bool hasDeliveryAddress(UserProfile? profile) {
  if (profile == null) return false;
  return profile.addressDetail.trim().isNotEmpty &&
      profile.hasDeliveryCoordinates;
}

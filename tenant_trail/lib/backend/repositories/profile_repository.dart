import '../models/profile_models.dart';
import '../models/user_profile.dart';

abstract interface class ProfileRepository {
  Future<UserProfile?> getCurrentProfile();

  Future<UserProfile> updateProfile({
    String? fullName,
    String? bio,
    String? avatarUrl,
  });

  Future<NotificationPrefs> getNotificationPrefs();

  Future<NotificationPrefs> updateNotificationPrefs({bool? push, bool? email});

  Future<List<LandlordManagedUnit>> listLandlordManagedUnits();

  Future<void> updateUnit({
    required String unitId,
    required String unitNumber,
    required String address,
    String? nickname,
  });

  Future<void> removeTenantOrUnit(String unitId);

  Future<TenantUnitDetails?> getTenantUnitDetails();

  Future<void> leaveCurrentUnit();
}

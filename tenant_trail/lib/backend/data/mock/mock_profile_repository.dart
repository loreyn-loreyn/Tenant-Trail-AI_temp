import '../../models/backend_exception.dart';
import '../../models/invite.dart';
import '../../models/profile_models.dart';
import '../../models/unit.dart';
import '../../models/user_profile.dart';
import '../../repositories/profile_repository.dart';
import 'mock_store.dart';

class MockProfileRepository implements ProfileRepository {
  MockProfileRepository(this._store);

  final MockStore _store;
  final Map<String, NotificationPrefs> _prefsByUser = {};

  @override
  Future<UserProfile?> getCurrentProfile() async => _store.currentProfile;

  @override
  Future<UserProfile> updateProfile({
    String? fullName,
    String? bio,
    String? avatarUrl,
  }) async {
    final profile = _store.currentProfile;
    if (profile == null) {
      throw const BackendException('Not signed in.', code: 'UNAUTHENTICATED');
    }
    final updated = profile.copyWith(
      fullName: fullName?.trim(),
      bio: bio?.trim(),
      avatarUrl: avatarUrl?.trim(),
    );
    _store.profiles[profile.id] = updated;
    return updated;
  }

  @override
  Future<NotificationPrefs> getNotificationPrefs() async {
    final userId = _store.currentUserId ?? 'guest';
    return _prefsByUser.putIfAbsent(
      userId,
      () => NotificationPrefs(userId: userId, push: true, email: false),
    );
  }

  @override
  Future<NotificationPrefs> updateNotificationPrefs({
    bool? push,
    bool? email,
  }) async {
    final current = await getNotificationPrefs();
    final updated = current.copyWith(push: push, email: email);
    _prefsByUser[current.userId] = updated;
    return updated;
  }

  @override
  Future<List<LandlordManagedUnit>> listLandlordManagedUnits() async {
    final userId = _store.currentUserId;
    if (userId == null) return const [];

    final landlordUnits = _store.units.values
        .where((u) => u.landlordId == userId)
        .toList();

    return landlordUnits.map((unit) {
      MockUnitMember? activeMember;
      for (final m in _store.unitMembers) {
        if (m.unitId == unit.id && m.isActive) {
          activeMember = m;
          break;
        }
      }

      if (activeMember != null) {
        return LandlordManagedUnit(
          unit: unit,
          activeTenant: _store.profiles[activeMember.tenantId],
        );
      }

      Invite? pending;
      for (final inv in _store.invites.values) {
        if (inv.unitId == unit.id && !inv.isUsed && !inv.isExpired) {
          pending = inv;
          break;
        }
      }
      return LandlordManagedUnit(unit: unit, pendingInvite: pending);
    }).toList();
  }

  @override
  Future<void> updateUnit({
    required String unitId,
    required String unitNumber,
    required String address,
    String? nickname,
  }) async {
    final existing = _store.units[unitId];
    if (existing == null) return;
    _store.units[unitId] = Unit(
      id: existing.id,
      landlordId: existing.landlordId,
      address: address.trim(),
      unitNumber: unitNumber.trim(),
      nickname: (nickname == null || nickname.trim().isEmpty)
          ? null
          : nickname.trim(),
    );
  }

  @override
  Future<void> removeTenantOrUnit(String unitId) async {
    final idx = _store.unitMembers.indexWhere(
      (m) => m.unitId == unitId && m.isActive,
    );
    if (idx != -1) {
      final old = _store.unitMembers[idx];
      _store.unitMembers[idx] = MockUnitMember(
        unitId: old.unitId,
        tenantId: old.tenantId,
        status: 'removed',
      );
      return;
    }
    _store.units.remove(unitId);
  }

  @override
  Future<TenantUnitDetails?> getTenantUnitDetails() async {
    final userId = _store.currentUserId;
    if (userId == null) return null;
    final unitId = _store.activeUnitIdForTenant(userId);
    if (unitId == null) return null;
    final unit = _store.units[unitId];
    if (unit == null) return null;
    final landlord =
        _store.profiles[unit.landlordId] ??
        UserProfile(id: unit.landlordId, fullName: 'Landlord', email: '');
    return TenantUnitDetails(unit: unit, landlord: landlord);
  }

  @override
  Future<void> leaveCurrentUnit() async {
    final userId = _store.currentUserId;
    if (userId == null) return;
    for (var i = 0; i < _store.unitMembers.length; i++) {
      final m = _store.unitMembers[i];
      if (m.tenantId == userId && m.isActive) {
        _store.unitMembers[i] = MockUnitMember(
          unitId: m.unitId,
          tenantId: m.tenantId,
          status: 'removed',
        );
      }
    }
  }
}

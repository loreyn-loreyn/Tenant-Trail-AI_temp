import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import '../../models/enums.dart';
import '../../models/invite.dart';
import '../../models/issue.dart';
import '../../models/issue_photo.dart';
import '../../models/unit.dart';
import '../../models/user_profile.dart';
import '../../models/issue_event.dart';
import '../../models/issue_note.dart';
import '../../models/issue_schedule.dart';

class MockUserSession {
  const MockUserSession({
    required this.userId,
    required this.role,
    required this.fullName,
    this.avatarUrl,
  });

  final String userId;
  final UserRole role;
  final String fullName;
  final String? avatarUrl;
}

class MockUnitMember {
  const MockUnitMember({
    required this.unitId,
    required this.tenantId,
    this.status = 'active',
  });

  final String unitId;
  final String tenantId;
  final String status;

  bool get isActive => status == 'active';
}

class MockStore {
  MockStore({
    String? initialUserId,
    Map<String, UserProfile>? profiles,
    Map<String, String>? passwordsByEmail,
    Map<String, Unit>? units,
    List<MockUnitMember>? unitMembers,
    Map<String, Invite>? invites,
    Map<String, Issue>? issues,
    Map<String, IssuePhoto>? photos,
    Map<String, Uint8List>? photoBytes,
    Map<String, IssueEvent>? events,
    Map<String, IssueNote>? notes,
    Map<String, IssueSchedule>? schedules,
    int initialIdCounter = 1,
    int initialTicketCounter = 100,
    Random? random,
  }) : _currentUserId = initialUserId,
       profiles = profiles ?? {},
       passwordsByEmail = passwordsByEmail ?? {},
       units = units ?? {},
       unitMembers = List<MockUnitMember>.of(unitMembers ?? const []),
       invites = invites ?? {},
       issues = issues ?? {},
       photos = photos ?? {},
       photoBytes = photoBytes ?? {},
       events = events ?? {},
       notes = notes ?? {},
       schedules = schedules ?? {},
       _idCounter = initialIdCounter,
       _ticketCounter = initialTicketCounter,
       _random = random ?? Random();

  static const demoLandlordEmail = 'landlord@tenanttrail.demo';
  static const demoTenantEmail = 'tenant@tenanttrail.demo';
  static const demoPassword = 'password123';
  static const demoInviteCode = '123456';
  static const demoWrongEmailCode = '654321';
  static const demoExpiredCode = '000000';
  static const demoOccupiedUnitCode = '999999';

  factory MockStore.seeded({String? initialUserId, UserRole? initialRole}) {
    const landlord = UserProfile(
      id: 'user-landlord-1',
      role: UserRole.landlord,
      fullName: 'Sarah Jenkins',
      email: demoLandlordEmail,
    );
    const tenant1 = UserProfile(
      id: 'user-tenant-1',
      role: UserRole.tenant,
      fullName: 'Mark Torres',
      email: demoTenantEmail,
    );
    const tenant2 = UserProfile(
      id: 'user-tenant-2',
      role: UserRole.tenant,
      fullName: 'Lena Cruz',
      email: 'lena@tenanttrail.demo',
    );

    const unit1 = Unit(
      id: 'unit-4b',
      landlordId: 'user-landlord-1',
      address: '1042 Maple Ave, Downtown',
      unitNumber: 'Unit 4B',
      nickname: 'Sunset Heights',
    );
    const unit2 = Unit(
      id: 'unit-12a',
      landlordId: 'user-landlord-1',
      address: '88 Pine Rd, Hillside',
      unitNumber: 'Unit 12A',
      nickname: 'Green Valley Estates',
    );
    const unit3 = Unit(
      id: 'unit-1c',
      landlordId: 'user-landlord-1',
      address: '1042 Maple Ave, Downtown',
      unitNumber: 'Unit 1C',
      nickname: 'Sunset Heights',
    );

    final now = DateTime.now().toUtc();

    final demoValidInvite = Invite(
      id: 'invite-demo-valid',
      code: demoInviteCode,
      unitId: unit3.id,
      tenantEmail: '',
      expiresAt: now.add(const Duration(days: 7)),
    );
    final demoWrongEmailInvite = Invite(
      id: 'invite-demo-wrong-email',
      code: demoWrongEmailCode,
      unitId: unit3.id,
      tenantEmail: 'other.person@example.com',
      expiresAt: now.add(const Duration(days: 7)),
    );
    final demoExpiredInvite = Invite(
      id: 'invite-demo-expired',
      code: demoExpiredCode,
      unitId: unit3.id,
      tenantEmail: '',
      expiresAt: now.subtract(const Duration(days: 1)),
    );
    final demoOccupiedInvite = Invite(
      id: 'invite-demo-occupied',
      code: demoOccupiedUnitCode,
      unitId: unit1.id,
      tenantEmail: '',
      expiresAt: now.add(const Duration(days: 7)),
    );

    final seededIssues = <String, Issue>{
      'issue-1': Issue(
        id: 'issue-1',
        ticketNo: 'TT-0001',
        unitId: unit1.id,
        reportedBy: tenant1.id,
        title: 'Plumbing: Kitchen sink pipe burst',
        category: 'Plumbing',
        urgency: Urgency.high,
        description: 'Water is leaking steadily under the kitchen sink.',
        status: IssueStatus.reported,
        isDraft: false,
        createdAt: now.subtract(const Duration(hours: 2)),
        updatedAt: now.subtract(const Duration(hours: 2)),
        unitNumber: unit1.unitNumber,
        reporterName: tenant1.fullName,
      ),
      'issue-2': Issue(
        id: 'issue-2',
        ticketNo: 'TT-0002',
        unitId: unit2.id,
        reportedBy: tenant2.id,
        title: 'Appliances: A/C maintenance check',
        category: 'Appliances',
        urgency: Urgency.mid,
        description: 'Bedroom air conditioner is blowing warm air.',
        status: IssueStatus.acknowledged,
        isDraft: false,
        createdAt: now.subtract(const Duration(hours: 5)),
        updatedAt: now.subtract(const Duration(hours: 4)),
        unitNumber: unit2.unitNumber,
        reporterName: tenant2.fullName,
      ),
      'issue-3': Issue(
        id: 'issue-3',
        ticketNo: 'TT-0003',
        unitId: unit1.id,
        reportedBy: landlord.id,
        title: 'Electrical: Hallway dimmer switch',
        category: 'Electrical',
        urgency: Urgency.low,
        description: 'Dimmer switch flickers occasionally at night.',
        status: IssueStatus.resolved,
        isDraft: false,
        createdAt: now.subtract(const Duration(days: 3)),
        updatedAt: now.subtract(const Duration(days: 1)),
        unitNumber: unit1.unitNumber,
        reporterName: landlord.fullName,
      ),
    };

    IssueEvent seedEvent(
      String id,
      String issueId,
      IssueEventType type,
      UserProfile actor,
      DateTime at,
    ) => IssueEvent(
      id: id,
      issueId: issueId,
      type: type,
      actorId: actor.id,
      actorName: actor.fullName,
      actorRole: actor.role,
      createdAt: at,
    );

    DateTime ago(Duration d) => now.subtract(d);

    final seededEvents = <String, IssueEvent>{
      for (final e in [
        seedEvent(
          'event-seed-1',
          'issue-1',
          IssueEventType.reported,
          tenant1,
          ago(const Duration(hours: 2)),
        ),
        seedEvent(
          'event-seed-2',
          'issue-2',
          IssueEventType.reported,
          tenant2,
          ago(const Duration(hours: 5)),
        ),
        seedEvent(
          'event-seed-3',
          'issue-2',
          IssueEventType.acknowledged,
          landlord,
          ago(const Duration(hours: 4)),
        ),
        seedEvent(
          'event-seed-4',
          'issue-3',
          IssueEventType.reported,
          landlord,
          ago(const Duration(days: 3)),
        ),
        seedEvent(
          'event-seed-5',
          'issue-3',
          IssueEventType.acknowledged,
          landlord,
          ago(const Duration(days: 2, hours: 23)),
        ),
        seedEvent(
          'event-seed-6',
          'issue-3',
          IssueEventType.scheduled,
          landlord,
          ago(const Duration(days: 2, hours: 20)),
        ),
        seedEvent(
          'event-seed-7',
          'issue-3',
          IssueEventType.scheduleConfirmed,
          tenant1,
          ago(const Duration(days: 2, hours: 18)),
        ),
        seedEvent(
          'event-seed-8',
          'issue-3',
          IssueEventType.inProgress,
          tenant1,
          ago(const Duration(days: 2, hours: 18)),
        ),
        seedEvent(
          'event-seed-9',
          'issue-3',
          IssueEventType.resolved,
          landlord,
          ago(const Duration(days: 1)),
        ),
      ])
        e.id: e,
    };

    final seededNotes = <String, IssueNote>{
      for (final n in [
        IssueNote(
          id: 'note-seed-1',
          issueId: 'issue-2',
          authorId: tenant2.id,
          authorName: tenant2.fullName,
          authorRole: UserRole.tenant,
          body: 'It only blows warm air in the afternoon.',
          createdAt: ago(const Duration(hours: 4, minutes: 40)),
        ),
        IssueNote(
          id: 'note-seed-2',
          issueId: 'issue-2',
          authorId: landlord.id,
          authorName: landlord.fullName,
          authorRole: UserRole.landlord,
          body: 'Thanks, I will find a technician and send a time.',
          createdAt: ago(const Duration(hours: 4)),
        ),
        IssueNote(
          id: 'note-seed-3',
          issueId: 'issue-3',
          authorId: landlord.id,
          authorName: landlord.fullName,
          authorRole: UserRole.landlord,
          body: 'Replaced the dimmer switch. Please tell me if it flickers again.',
          createdAt: ago(const Duration(days: 1, hours: 1)),
        ),
      ])
        n.id: n,
    };

    final seededSchedules = <String, IssueSchedule>{
      'issue-3': IssueSchedule(
        id: 'schedule-seed-1',
        issueId: 'issue-3',
        startsAt: ago(const Duration(days: 2)),
        endsAt: ago(const Duration(days: 1, hours: 22)),
        proposedBy: landlord.id,
        status: ScheduleStatus.confirmed,
        updatedAt: ago(const Duration(days: 2, hours: 18)),
      ),
    };

    final startUserId =
        initialUserId ??
        switch (initialRole) {
          UserRole.landlord => landlord.id,
          UserRole.tenant => tenant1.id,
          null => null,
        };

    return MockStore(
      initialUserId: startUserId,
      profiles: {
        landlord.id: landlord,
        tenant1.id: tenant1,
        tenant2.id: tenant2,
      },
      passwordsByEmail: {
        landlord.email.toLowerCase(): demoPassword,
        tenant1.email.toLowerCase(): demoPassword,
        tenant2.email.toLowerCase(): demoPassword,
      },
      units: {unit1.id: unit1, unit2.id: unit2, unit3.id: unit3},
      unitMembers: const [
        MockUnitMember(unitId: 'unit-4b', tenantId: 'user-tenant-1'),
        MockUnitMember(unitId: 'unit-12a', tenantId: 'user-tenant-2'),
      ],
      invites: {
        demoValidInvite.id: demoValidInvite,
        demoWrongEmailInvite.id: demoWrongEmailInvite,
        demoExpiredInvite.id: demoExpiredInvite,
        demoOccupiedInvite.id: demoOccupiedInvite,
      },
      issues: seededIssues,
      events: seededEvents,
      notes: seededNotes,
      schedules: seededSchedules,
      initialIdCounter: 10,
      initialTicketCounter: 4,
    );
  }

  // Auth, units, invites (from staging)
  final Map<String, UserProfile> profiles;
  final Map<String, String> passwordsByEmail;
  final Map<String, Unit> units;
  final List<MockUnitMember> unitMembers;
  final Map<String, Invite> invites;

  // Issues (from log-issue)
  final Map<String, Issue> issues;
  final Map<String, IssuePhoto> photos;
  final Map<String, Uint8List> photoBytes;
  final Map<String, IssueEvent> events;
  final Map<String, IssueNote> notes;

  final Map<String, IssueSchedule> schedules;

  final StreamController<String> _noteChanges =
      StreamController<String>.broadcast();

  Stream<String> get noteChanges => _noteChanges.stream;

  void notifyNotesChanged(String issueId) {
    if (!_noteChanges.isClosed) _noteChanges.add(issueId);
  }

  final StreamController<String?> _authController =
      StreamController<String?>.broadcast();
  final Random _random;
  int _idCounter;
  int _ticketCounter;
  String? _currentUserId;

  String? get currentUserId => _currentUserId;

  UserProfile? get currentProfile =>
      _currentUserId == null ? null : profiles[_currentUserId];

  Stream<String?> get authStateChanges => _authController.stream;

  void setCurrentUserId(String? userId) {
    _currentUserId = userId;
    if (!_authController.isClosed) {
      _authController.add(userId);
    }
  }

  UserProfile? findProfileByEmail(String email) {
    final normalized = email.trim().toLowerCase();
    for (final profile in profiles.values) {
      if (profile.email.trim().toLowerCase() == normalized) {
        return profile;
      }
    }
    return null;
  }

  // Compatibility for the issue repository

  MockUserSession? _sessionFor(UserProfile profile) {
    final role = profile.role;
    if (role == null) return null;
    return MockUserSession(
      userId: profile.id,
      role: role,
      fullName: profile.fullName,
    );
  }

  MockUserSession get currentUser {
    final profile = currentProfile;
    final session = profile == null ? null : _sessionFor(profile);
    if (session == null) {
      throw StateError('No signed-in user with a role in MockStore.');
    }
    return session;
  }

  set currentUser(MockUserSession session) {
    setCurrentUserId(session.userId);
  }

  Map<String, MockUserSession> get users {
    final result = <String, MockUserSession>{};
    for (final profile in profiles.values) {
      final session = _sessionFor(profile);
      if (session != null) result[profile.id] = session;
    }
    return result;
  }

  // Units and tenants

  String? activeUnitIdForTenant(String tenantId) {
    for (final member in unitMembers) {
      if (member.tenantId == tenantId && member.isActive) {
        return member.unitId;
      }
    }
    return null;
  }

  bool unitHasActiveTenant(String unitId) {
    return unitMembers.any(
      (member) => member.unitId == unitId && member.isActive,
    );
  }

  String? currentTenantUnitId() {
    final user = currentProfile;
    if (user == null || user.role != UserRole.tenant) return null;
    return activeUnitIdForTenant(user.id);
  }

  List<Unit> currentLandlordUnits() {
    final user = currentProfile;
    if (user == null || user.role != UserRole.landlord) return const [];
    return [
      for (final unit in units.values)
        if (unit.landlordId == user.id) unit,
    ];
  }

  // Access rules for issues

  bool canAccessUnit(MockUserSession user, String unitId) {
    final unit = units[unitId];
    if (unit == null) return false;
    return switch (user.role) {
      UserRole.landlord => unit.landlordId == user.userId,
      UserRole.tenant => activeUnitIdForTenant(user.userId) == unitId,
    };
  }

  bool canReadIssue(MockUserSession user, Issue issue) {
    if (issue.isDraft) {
      return issue.reportedBy == user.userId;
    }
    return canAccessUnit(user, issue.unitId);
  }

  List<IssuePhoto> photosForIssue(String issueId) => [
    for (final photo in photos.values)
      if (photo.issueId == issueId) photo,
  ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  List<IssueEvent> eventsForIssue(String issueId) => [
    for (final event in events.values)
      if (event.issueId == issueId) event,
  ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  List<IssueNote> notesForIssue(String issueId) => [
    for (final note in notes.values)
      if (note.issueId == issueId) note,
  ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  IssueEvent addEvent(
    String issueId,
    IssueEventType type,
    String? actorId, {
    String? message,
  }) {
    final actor = actorId == null ? null : profiles[actorId];
    final event = IssueEvent(
      id: nextId('event'),
      issueId: issueId,
      type: type,
      actorId: actorId,
      actorName: actor?.fullName,
      actorRole: actor?.role,
      message: message,
      createdAt: DateTime.now().toUtc(),
    );
    events[event.id] = event;
    return event;
  }

  // Id generators

  String nextId(String prefix) {
    final id = '$prefix-${_idCounter++}';
    return id;
  }

  String nextTicketNo() {
    final number = _ticketCounter++;
    return 'TT-${number.toString().padLeft(4, '0')}';
  }

  String generateSixDigitCode() {
    final existingCodes = invites.values.map((invite) => invite.code).toSet();
    for (var attempt = 0; attempt < 100; attempt++) {
      final candidate = _random.nextInt(1000000).toString().padLeft(6, '0');
      if (!existingCodes.contains(candidate)) {
        return candidate;
      }
    }
    throw StateError('Unable to generate unique 6-digit invite code.');
  }

  void dispose() {
    _authController.close();
    _noteChanges.close();
  }
}

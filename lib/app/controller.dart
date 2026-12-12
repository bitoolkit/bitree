import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../academics/controller.dart';
import '../agenda/controller.dart';
import '../campus_card/controller.dart';
import '../classrooms/repository.dart';
import '../core/platform/campus_card_platform.dart';
import '../core/platform/system_palette.dart';
import '../mooc/controller.dart';
import '../mooc/storage.dart';
import '../schedule/controller.dart';
import '../schedule/store.dart';
import '../school/controller.dart';
import '../school/service.dart';
import '../school/storage.dart';
import '../sync/controller.dart';
import '../ui/course_palette.dart';
import 'settings_controller.dart';

/// Composes feature state and owns application startup.
/// Feature changes are observed by their views, not relayed through this object.
class AppController extends ChangeNotifier {
  AppController({
    required ScheduleStore store,
    required SchoolService school,
    required SchoolStorage schoolStorage,
    required SharedPreferencesAsync preferences,
    required this.agenda,
    required this.academics,
    SystemPaletteSource? systemPaletteSource,
    Future<Map<String, CoursePalette>> Function()? coursePaletteLoader,
    MoocStorage? moocStorage,
    CampusCardController? campusCard,
    CampusCardPlatform? campusCardPlatform,
  }) : settings = AppSettingsController(
         preferences,
         systemPaletteSource: systemPaletteSource,
         coursePaletteLoader: coursePaletteLoader,
       ),
       timetable = TimetableController(store),
       campusCard = campusCard ?? CampusCardController(),
       campusCardPlatform = campusCardPlatform ?? CampusCardPlatform() {
    this.school = SchoolController(
      service: school,
      storage: schoolStorage,
      timetable: timetable,
      agenda: agenda,
      academics: academics,
    );
    classroomRepository = ClassroomRepository(this.school);
    mooc = MoocController(
      storage: moocStorage ?? MoocStorage(),
      agenda: agenda,
    );
    sync = SyncController(
      school: this.school,
      mooc: mooc,
      timetable: timetable,
      agenda: agenda,
    );
    settings.deadlineCutoff.addListener(_updateDeadlineCutoff);
    _updateDeadlineCutoff();
  }

  void _updateDeadlineCutoff() =>
      agenda.setDeadlineCutoff(settings.deadlineCutoff.value);

  final AppSettingsController settings;
  final TimetableController timetable;
  late final SchoolController school;
  late final ClassroomRepository classroomRepository;
  final AgendaController agenda;
  final AcademicController academics;
  late final MoocController mooc;
  late final SyncController sync;
  final CampusCardController campusCard;
  final CampusCardPlatform campusCardPlatform;
  Future<void>? _firstFrameLoad;
  Future<void>? _fullLoad;
  bool _ready = false;
  bool _disposed = false;

  bool get ready => _ready;

  /// Loads only the local state needed to paint the first frame with final
  /// theme, locale, schedule, and agenda data.
  Future<void> prepareFirstFrame() => _firstFrameLoad ??= Future.wait<void>([
    timetable.load(),
    agenda.load(),
    settings.initialize(),
  ]);

  Future<void> initialize() => _fullLoad ??= _initialize();

  Future<void> _initialize() async {
    await prepareFirstFrame();
    if (_disposed) return;
    await Future.wait<void>([
      school.loadAccount().then((_) => academics.load(school.username)),
      mooc.load(),
      campusCard.load(),
      settings.loadCoursePalettes(),
      settings.syncWidgetPalettes(),
    ]);
    if (_disposed) return;
    _ready = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    settings.deadlineCutoff.removeListener(_updateDeadlineCutoff);
    settings.dispose();
    sync.dispose();
    classroomRepository.dispose();
    school.dispose();
    mooc.dispose();
    campusCard.dispose();
    campusCardPlatform.dispose();
    timetable.dispose();
    agenda.dispose();
    academics.dispose();
    super.dispose();
  }
}

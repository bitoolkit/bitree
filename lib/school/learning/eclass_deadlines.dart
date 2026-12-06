import '../../agenda/deadline_source.dart';
import '../../agenda/model.dart';
import '../../core/async/cancelable_request.dart';
import '../../core/json.dart';
import '../errors.dart';
import '../session.dart';

Future<Map<String, dynamic>> _eclassJson(
  SchoolSession session,
  String path, {
  Object? body,
}) async {
  final response = await session.request(
    DeadlineSource.eclass.origin.resolve(path),
    jsonBody: body,
    headers: {
      'Accept': 'application/json',
      'X-Requested-With': 'XMLHttpRequest',
    },
    stopAtLogin: true,
  );
  if (response.text.trimLeft().startsWith('<')) throw const SessionExpired();
  return response.json;
}

Future<List<AgendaEntry>> fetchEclassDeadlines(SchoolSession session) async {
  final tasks = await _courseTasks(session);

  return [
    for (final task in tasks)
      AgendaEntry(
        id: task.isExam ? 'eclass-exam-${task.id}' : 'eclass-${task.id}',
        title: task.title,
        kind: AgendaKind.deadline,
        startsAt: _eclassDate(task.deadline),
        startOnly: task.startOnly,
        done: task.done,
        course: task.course,
        source: DeadlineSource.eclass,
        local: false,
        url: DeadlineSource.eclass.origin.resolve(
          task.isExam
              ? '/course/${Uri.encodeComponent(task.courseId)}/exam'
              : '/course/${Uri.encodeComponent(task.courseId)}'
                    '/learning-activity#/${task.id}',
        ),
      ),
  ];
}

const _coursePageSize = 10;

Future<List<_EclassTask>> _courseTasks(SchoolSession session) async {
  final first = await _coursePage(session, 1);
  final courses = [...first.rows];
  if (first.pages case final pages?) {
    if (pages > 1) {
      final rest = await Future.wait([
        for (var page = 2; page <= pages; page++) _coursePage(session, page),
      ], eagerError: true);
      for (final result in rest) {
        courses.addAll(result.rows);
      }
    }
  } else if (first.rows.length >= _coursePageSize) {
    var page = 2;
    while (true) {
      final next = await _coursePage(session, page);
      courses.addAll(next.rows);
      if (next.rows.isEmpty ||
          (next.pages != null
              ? page >= next.pages!
              : next.rows.length < _coursePageSize)) {
        break;
      }
      page++;
    }
  }

  final outcomes = await Future.wait([
    for (final course in courses) ...[
      _courseTasksFor(session, course),
      _courseTasksFor(session, course, exams: true),
    ],
  ], eagerError: true);

  final result = <_EclassTask>[];
  final taskIds = <(bool, String)>{};
  Object? firstFailure;
  StackTrace? firstStack;
  for (final outcome in outcomes) {
    if (outcome.tasks == null) {
      firstFailure ??= outcome.error;
      firstStack ??= outcome.stack;
      continue;
    }
    for (final task in outcome.tasks!) {
      if (taskIds.add((task.isExam, task.id))) result.add(task);
    }
  }
  if (result.isEmpty && firstFailure != null) {
    Error.throwWithStackTrace(firstFailure, firstStack!);
  }
  return result;
}

Future<({List<Map<String, dynamic>> rows, int? pages})> _coursePage(
  SchoolSession session,
  int page,
) async {
  final response = await _eclassJson(
    session,
    '/api/my-courses',
    body: {
      'page': page,
      'page_size': _coursePageSize,
      'fields': 'id,name',
      'conditions': {},
    },
  );
  final rows = [
    for (final value in jsonListField(response, 'courses'))
      jsonObject(value, 'courses[]'),
  ];
  final pagesValue = response['pages'];
  final pages = pagesValue == null
      ? null
      : pagesValue is num
      ? pagesValue.toInt()
      : throw const FormatException('pages 格式不正确');
  return (rows: rows, pages: pages);
}

Future<_CourseTasks> _courseTasksFor(
  SchoolSession session,
  Map<String, dynamic> course, {
  bool exams = false,
}) async {
  try {
    final courseId = _identifier(course['id'], 'course.id');
    final courseName = jsonStringField(course, 'name');
    // Keep the two endpoints independent: an unavailable exam list must not
    // discard homework deadlines (or vice versa).
    if (exams) {
      return (
        tasks: await _courseExams(session, courseId, courseName),
        error: null,
        stack: null,
      );
    }
    final response = await _eclassJson(
      session,
      '/api/courses/${Uri.encodeComponent(courseId)}/activities',
    );
    final tasks = [
      for (final value in jsonListField(response, 'activities'))
        ?_taskFromActivity(
          jsonObject(value, 'activities[]'),
          courseId: courseId,
          courseName: courseName,
        ),
    ];

    final statuses = <String, bool>{};
    if (tasks.any((task) => task.activityType == 'homework')) {
      try {
        statuses.addAll(await _homeworkSubmissionStatuses(session, courseId));
      } on RequestCancelled {
        rethrow;
      } on SessionExpired {
        rethrow;
      } on Exception {
        // Older server builds may not expose the course-level endpoint.
      }
    }

    final pending = [
      for (final task in tasks)
        if (!statuses.containsKey(task.id)) task,
    ];
    final fallback = await Future.wait([
      for (final task in pending) _submitted(session, task.id),
    ], eagerError: true);
    var fallbackIndex = 0;

    return (
      tasks: [
        for (final task in tasks)
          (
            id: task.id,
            title: task.title,
            courseId: task.courseId,
            course: task.course,
            deadline: task.deadline,
            activityType: task.activityType,
            isExam: false,
            startOnly: false,
            done:
                statuses[task.id] ??
                (statuses.containsKey(task.id)
                    ? false
                    : fallback[fallbackIndex++]),
          ),
      ],
      error: null,
      stack: null,
    );
  } on RequestCancelled {
    rethrow;
  } on SessionExpired {
    rethrow;
  } on Exception catch (error, stack) {
    return (tasks: null, error: error, stack: stack);
  }
}

Future<List<_EclassTask>> _courseExams(
  SchoolSession session,
  String courseId,
  String courseName,
) async {
  const pageSize = 100;
  final tasks = <_EclassTask>[];
  var page = 1;
  while (true) {
    final response = await _eclassJson(
      session,
      '/api/courses/${Uri.encodeComponent(courseId)}'
      '/exam-list?page=$page&page_size=$pageSize',
    );
    final rows = jsonListField(response, 'exams');
    for (final value in rows) {
      final exam = jsonObject(value, 'exams[]');
      final end = _optionalExamDate(exam['end_time'], 'exam.end_time');
      final startOnly = end == null;
      // Preserve open-ended practices as start-only entries rather than
      // inventing a deadline from their opening time or per-attempt limit.
      final anchor =
          end ?? _optionalExamDate(exam['start_time'], 'exam.start_time');
      if (anchor == null) continue;
      final submissions =
          jsonIntOrNull(exam['submission_count'], 'exam.submission_count') ?? 0;
      tasks.add((
        id: _identifier(exam['id'], 'exam.id'),
        title: jsonStringOrNull(exam['title'], 'exam.title') ?? '未命名测试',
        courseId: courseId,
        course: courseName,
        deadline: anchor,
        activityType: 'exam',
        isExam: true,
        startOnly: startOnly,
        // Neither submit_times nor is_closed reliably describes whether I
        // submitted. Makeup completion semantics still need separate evidence.
        done: submissions > 0,
      ));
    }
    final pages = jsonIntOrNull(response['pages'], 'pages');
    if (rows.isEmpty || (pages != null ? page >= pages : rows.length < pageSize)) {
      break;
    }
    page++;
  }
  return tasks;
}

String? _optionalExamDate(Object? value, String field) {
  final date = jsonStringOrNull(value, field);
  return date == null || date.isEmpty || date == 'null' ? null : date;
}

Future<Map<String, bool>> _homeworkSubmissionStatuses(
  SchoolSession session,
  String courseId,
) async {
  final response = await _eclassJson(
    session,
    '/api/course/${Uri.encodeComponent(courseId)}'
    '/homework/submission-status?no-intercept=true',
  );
  return {
    for (final value in jsonListField(response, 'homework_activities'))
      if (jsonObject(value, 'homework_activities[]') case final activity)
        _identifier(activity['id'], 'homework_activities[].id'):
            jsonStringOrNull(
              activity['status_code'],
              'homework_activities[].status_code',
            ) ==
            'submitted',
  };
}

_EclassTask? _taskFromActivity(
  Map<String, dynamic> task, {
  required String courseId,
  required String courseName,
}) {
  if (task['type'] == 'material') return null;
  final deadline = _deadline(task);
  if (deadline == null) return null;
  return (
    id: _identifier(task['id'], 'activity.id'),
    title: jsonStringOrNull(task['title'], 'activity.title') ?? '未命名作业',
    courseId: courseId,
    course: courseName,
    deadline: deadline,
    activityType: jsonStringOrNull(task['type'], 'activity.type') ?? '',
    isExam: false,
    startOnly: false,
    done: false,
  );
}

String? _deadline(Map<String, dynamic> task) {
  final deadline = jsonStringOrNull(
    task['end_time'] ?? task['visible_end_at'],
    'activity deadline',
  );
  return deadline == null || deadline.isEmpty || deadline == 'null'
      ? null
      : deadline;
}

Future<bool> _submitted(SchoolSession session, String id) async {
  final detail = await _eclassJson(
    session,
    '/api/activities/${Uri.encodeComponent(id)}',
  );
  return (jsonIntOrNull(detail['user_submit_count'], 'user_submit_count') ??
          0) >
      0;
}

String _identifier(Object? value, String field) {
  if (value is String && value.isNotEmpty) return value;
  if (value is int) return '$value';
  throw FormatException('$field 格式不正确');
}

DateTime _eclassDate(String value) {
  final parsed = DateTime.parse(value.replaceAll('/', '-'));
  if (RegExp(r'(Z|[+-]\d{2}:\d{2})$').hasMatch(value)) {
    return parsed.toUtc().add(const Duration(hours: 8));
  }
  return DateTime.utc(
    parsed.year,
    parsed.month,
    parsed.day,
    parsed.hour,
    parsed.minute,
    parsed.second,
  );
}

typedef _EclassTask = ({
  String id,
  String title,
  String courseId,
  String course,
  String deadline,
  String activityType,
  bool isExam,
  bool startOnly,
  bool done,
});

typedef _CourseTasks = ({
  List<_EclassTask>? tasks,
  Object? error,
  StackTrace? stack,
});

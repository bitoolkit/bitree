enum CampusCardIssue {
  invalidLink,
  authFailed,
  networkFailed,
  timeout,
  storageUnavailable,
}

class CampusCardFailure implements Exception {
  const CampusCardFailure(this.issue, {this.detail});

  final CampusCardIssue issue;
  final String? detail;

  @override
  String toString() => detail == null ? issue.name : '${issue.name}: $detail';
}

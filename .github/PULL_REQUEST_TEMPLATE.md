## Summary

Describe the problem and the smallest change that solves it.

## Safety and privacy impact

Describe changes to data handling, permissions, networking, health output,
medication behavior, migrations, and failure modes. Write “none” only after
checking each category.

## Verification

- [ ] `dart format --output=none --set-exit-if-changed lib test pigeons`
- [ ] `flutter analyze`
- [ ] `flutter test`
- [ ] I used synthetic data and included no health data, secrets, or device identifiers.
- [ ] New code, data, and assets have documented provenance and compatible licenses.
- [ ] Privacy, disclaimer, permissions, store declarations, and docs are updated where behavior changed.
- [ ] No path turns missing or invalid clinical evidence into a successful safety assessment.
- [ ] Every commit has a DCO `Signed-off-by` line (`git commit -s`).

## Reviewer notes

Call out areas requiring security, privacy, accessibility, legal, or clinical
review. Do not merge a safety-sensitive change based solely on this checklist.

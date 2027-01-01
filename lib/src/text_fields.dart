import 'package:all_screens_test/src/behind_modal.dart';
import 'package:all_screens_test/src/paragraphs.dart';
import 'package:all_screens_test/src/scroll_through.dart';
import 'package:all_screens_test/src/widget_types.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Finds the widgets whose type is one of [types], such as
/// `{TextField, CupertinoTextField}`.
///
/// One inside another counts as a part of it: with
/// `{TextFormField, TextField}`, a `TextFormField` is found once.
Finder findTextFields(Set<Type> types) => find.byElementPredicate(
  (element) => _isOneOf(element, types) && !isInsideType(element, types),
  description: 'text field of type ${types.join(' or ')}',
);

/// Expects every text field to be in a widget whose type is one of [types],
/// scrolling through the page to reach them all: the checks on text fields
/// skip the others.
///
/// A field is what Flutter builds an [EditableText] for, a `SelectableText`
/// included. Without [readOnly], those the user cannot type into are left out.
/// Those behind a modal, such as a dialog or an open drawer, always are, and so
/// are the hidden ones that keep their room. One with an opacity of 0 that
/// takes taps is not hidden.
Future<void> expectNoOtherTextFields(
  WidgetTester tester,
  Set<Type> types, {
  bool readOnly = true,
}) => scrollThrough(tester, () async {
  for (final element in find.byType(EditableText).evaluate()) {
    if (_isOneOf(element, types) ||
        isInsideType(element, types) ||
        isBehindModal(element) ||
        isHiddenField(element) ||
        (!readOnly && (element.widget as EditableText).readOnly)) {
      continue;
    }
    fail(
      'a text field is of a type that is not in textFields, so it would not '
      'be checked. Add its type, which is one of the widgets around it, '
      'innermost first: ${_widgetsAround(element).join(', ')}',
    );
  }
});

bool _isOneOf(Element element, Set<Type> types) =>
    types.contains(element.widget.runtimeType);

/// The types of the nearest widgets with a state around [element], where a
/// text field is, without the private ones.
List<String> _widgetsAround(Element element) {
  final names = <String>[];
  element.visitAncestorElements((ancestor) {
    final name = '${ancestor.widget.runtimeType}';
    if (ancestor is StatefulElement && !name.startsWith('_')) {
      names.add(name);
    }
    return names.length < 10;
  });
  return names;
}

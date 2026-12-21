enum AppSection { home, tasks, notes, calendar }

enum SectionBackgroundStyle { solid, gradient, pattern, image }

extension SectionBackgroundStyleLabel on SectionBackgroundStyle {
  String get label => switch (this) {
    SectionBackgroundStyle.solid => 'Solid',
    SectionBackgroundStyle.gradient => 'Gradient',
    SectionBackgroundStyle.pattern => 'Pattern',
    SectionBackgroundStyle.image => 'Brand image',
  };
}

/// One constructor parameter of a component.
class Property {
  const Property(
    this.name,
    this.type,
    this.description, {
    this.defaultValue,
    this.isRequired = false,
  });

  final String name;
  final String type;
  final String description;

  /// Default as written in the source, if there is one.
  final String? defaultValue;
  final bool isRequired;
}

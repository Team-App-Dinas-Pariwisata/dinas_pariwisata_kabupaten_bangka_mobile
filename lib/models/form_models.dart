class FieldOption {
  final String label;
  final dynamic value;
  final dynamic parentValue;
  const FieldOption(this.label, this.value, {this.parentValue});

  factory FieldOption.fromJson(Map<String, dynamic> json) => FieldOption(
        '${json['label'] ?? ''}',
        json['value'],
        parentValue: json['parentValue'] ?? json['kecamatan_id'],
      );
}

class FormFieldConfig {
  final String key;
  final String label;
  final String type;
  final bool required;
  final String? placeholder;
  final String? lookup;
  final String? dependsOn;
  final List<FieldOption> options;
  final dynamic defaultValue;
  final num? min;
  final num? max;
  final String? fileKind;
  final String? help;

  const FormFieldConfig({
    required this.key,
    required this.label,
    this.type = 'text',
    this.required = false,
    this.placeholder,
    this.lookup,
    this.dependsOn,
    this.options = const [],
    this.defaultValue,
    this.min,
    this.max,
    this.fileKind,
    this.help,
  });
}

class ResourceConfig {
  final String key;
  final String label;
  final List<FormFieldConfig> fields;
  final List<String> titleKeys;
  const ResourceConfig({
    required this.key,
    required this.label,
    required this.fields,
    required this.titleKeys,
  });
}

class SubmissionStepConfig {
  final String title;
  final String shortTitle;
  final String description;
  final List<FormFieldConfig> fields;
  const SubmissionStepConfig(this.title, this.shortTitle, this.description, this.fields);
}

class SubmissionConfig {
  final String type;
  final String title;
  final String subtitle;
  final List<SubmissionStepConfig> steps;
  const SubmissionConfig(this.type, this.title, this.subtitle, this.steps);
}

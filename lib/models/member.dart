class Member {
  int? id;
  String name;
  String relation;
  int? age;
  String? gender;

  Member({this.id, required this.name, required this.relation, this.age, this.gender});

  factory Member.fromJson(Map<String, dynamic> j) => Member(
        id: j['id'] as int?,
        name: j['name'] as String,
        relation: j['relation'] as String,
        age: j['age'] as int?,
        gender: j['gender'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'relation': relation,
        'age': age,
        'gender': gender,
      };

  Member copyWith({int? id, String? name, String? relation, int? age, String? gender}) {
    return Member(
      id: id ?? this.id,
      name: name ?? this.name,
      relation: relation ?? this.relation,
      age: age ?? this.age,
      gender: gender ?? this.gender,
    );
  }
}

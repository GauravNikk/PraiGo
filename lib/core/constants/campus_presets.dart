import 'package:flutter/material.dart';

class HangoutCategoryPreset {
  const HangoutCategoryPreset({
    required this.id,
    required this.label,
    required this.icon,
    required this.tint,
    required this.imageUrl,
  });

  final String id;
  final String label;
  final IconData icon;
  final Color tint;
  final String imageUrl;
}

class StartTimePreset {
  const StartTimePreset({required this.label, required this.offset});

  final String label;
  final Duration offset;
}

class CampusPresets {
  CampusPresets._();

  static const locations = [
    'Nescafe',
    'Library Lawns',
    'Basketball Court',
    'Main Canteen',
    'Hostel 4 Common Room',
    'SAC Steps',
  ];

  static const categories = [
    HangoutCategoryPreset(
      id: 'chai',
      label: 'Chai',
      icon: Icons.local_cafe_rounded,
      tint: Color(0xFFD97706),
      imageUrl:
          'https://images.unsplash.com/photo-1514432324607-a09d9b4aefdd?auto=format&fit=crop&w=900&q=80',
    ),
    HangoutCategoryPreset(
      id: 'sports',
      label: 'Sports',
      icon: Icons.sports_basketball_rounded,
      tint: Color(0xFFFF5733),
      imageUrl:
          'https://images.unsplash.com/photo-1571806714291-22fd2f6e6989?auto=format&fit=crop&w=900&q=80',
    ),
    HangoutCategoryPreset(
      id: 'study',
      label: 'Study',
      icon: Icons.menu_book_rounded,
      tint: Color(0xFF3B82F6),
      imageUrl:
          'https://images.unsplash.com/photo-1523240795612-9a054b0db644?auto=format&fit=crop&w=900&q=80',
    ),
    HangoutCategoryPreset(
      id: 'walk',
      label: 'Walk',
      icon: Icons.directions_walk_rounded,
      tint: Color(0xFF16A34A),
      imageUrl:
          'https://images.unsplash.com/photo-1529156069898-49953e39b3ac?auto=format&fit=crop&w=900&q=80',
    ),
    HangoutCategoryPreset(
      id: 'food',
      label: 'Food',
      icon: Icons.ramen_dining_rounded,
      tint: Color(0xFFEC4899),
      imageUrl:
          'https://images.unsplash.com/photo-1569718212165-3a8278d5f624?auto=format&fit=crop&w=900&q=80',
    ),
  ];

  static const startTimes = [
    StartTimePreset(label: '+15m', offset: Duration(minutes: 15)),
    StartTimePreset(label: '+30m', offset: Duration(minutes: 30)),
    StartTimePreset(label: '+1h', offset: Duration(hours: 1)),
    StartTimePreset(label: '+2h', offset: Duration(hours: 2)),
  ];

  static const mockUserNames = {
    'me_gaurav': 'Gaurav',
    'u_ananya': 'Ananya',
    'u_rohan': 'Rohan',
    'u_meera': 'Meera',
    'u_kabir': 'Kabir',
    'u_tanya': 'Tanya',
    'u_arjun': 'Arjun',
    'u_priya': 'Priya',
    'u_dev': 'Dev',
    'u_sara': 'Sara',
    'u_nikhil': 'Nikhil',
    'u_riya': 'Riya',
    'u_sid': 'Sid',
  };

  static const planTypeOptions = [
    (id: 'chai', label: 'Chai / Coffee', icon: Icons.local_cafe_rounded),
    (id: 'food', label: 'Snacks / Food', icon: Icons.fastfood_rounded),
    (id: 'game', label: 'Game / Sport', icon: Icons.sports_esports_rounded),
    (id: 'discussion', label: 'Topic Talk', icon: Icons.forum_rounded),
    (id: 'other', label: 'Activity', icon: Icons.auto_awesome_rounded),
  ];

  static const quickPlanTemplates = [
    (title: 'Adrak chai & coffee round', type: 'chai'),
    (title: 'Quick UNO / Codenames', type: 'game'),
    (title: 'Open topic discussion', type: 'discussion'),
    (title: 'Maggi & samosa run', type: 'food'),
    (title: 'Playlist & photo walk', type: 'other'),
  ];

  static IconData planIcon(String type) => switch (type) {
    'chai' => Icons.local_cafe_rounded,
    'food' => Icons.fastfood_rounded,
    'game' => Icons.sports_esports_rounded,
    'discussion' => Icons.forum_rounded,
    _ => Icons.auto_awesome_rounded,
  };

  static HangoutCategoryPreset categoryFor(String id) =>
      categories.firstWhere((c) => c.id == id, orElse: () => categories.first);

  static String displayNameFor(String userId, {String? fallback}) {
    if (mockUserNames[userId] case final name?) return name;
    if (fallback != null && fallback.trim().isNotEmpty) return fallback.trim();

    final raw = userId.replaceAll(RegExp(r'^(me_|u_)'), '');
    if (raw.isEmpty) return 'Student';
    return '${raw[0].toUpperCase()}${raw.substring(1)}';
  }
}

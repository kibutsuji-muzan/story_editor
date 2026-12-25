import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../document/story_document.dart';
import '../features/text/text_layer.dart';
import '../features/sticker/sticker_layer.dart';
import '../features/timer/timer_layer.dart';
import '../core/models/transform_data.dart';

typedef TemplateDocumentBuilder = StoryDocument Function();

/// Descriptor for a pre-designed Story Template.
class StoryTemplate {
  final String id;
  final String name;
  final String category;
  final IconData icon;
  final List<int> gradientColors;
  final TemplateDocumentBuilder createDocument;

  const StoryTemplate({
    required this.id,
    required this.name,
    required this.category,
    required this.icon,
    required this.gradientColors,
    required this.createDocument,
  });
}

/// Central Template Registry with ready-to-use story layouts.
class TemplateRegistry {
  static final TemplateRegistry instance = TemplateRegistry._internal();

  TemplateRegistry._internal() {
    _registerDefaultTemplates();
  }

  final List<StoryTemplate> _templates = [];

  List<StoryTemplate> get allTemplates => List.unmodifiable(_templates);

  void register(StoryTemplate template) {
    _templates.add(template);
  }

  void _registerDefaultTemplates() {
    // 1. Birthday Celebration
    register(StoryTemplate(
      id: 'template_birthday',
      name: 'Birthday Party',
      category: 'Celebration',
      icon: LucideIcons.cake,
      gradientColors: [0xFFFF5E3A, 0xFFFF2A68],
      createDocument: () {
        final now = DateTime.now();
        return StoryDocument(
          id: 'bday_${now.millisecondsSinceEpoch}',
          createdAt: now,
          updatedAt: now,
          backgroundGradient: [0xFFFF5E3A, 0xFFFF2A68],
          effectId: 'sparkles',
          elements: [
            TextLayer(
              id: 'text_bday_1',
              text: 'HAPPY BIRTHDAY! 🎉',
              color: Colors.white,
              fontFamily: 'Inter',
              transform: TransformData(
                matrix: Matrix4.identity()..setTranslationRaw(0.0, -140.0, 0.0),
              ),
            ).toJson(),
            TextLayer(
              id: 'text_bday_2',
              text: 'May all your wishes come true ✨',
              color: Colors.amberAccent,
              fontFamily: 'DancingScript',
              transform: TransformData(
                matrix: Matrix4.identity()..setTranslationRaw(0.0, -60.0, 0.0),
              ),
            ).toJson(),
            StickerLayer(
              id: 'sticker_bday_1',
              url: '🎂',
              transform: TransformData(
                matrix: Matrix4.identity()..setTranslationRaw(0.0, 40.0, 0.0),
              ),
            ).toJson(),
          ],
        );
      },
    ));

    // 2. Flash Sale Promo
    register(StoryTemplate(
      id: 'template_sale',
      name: 'Flash Sale 50% OFF',
      category: 'Business',
      icon: LucideIcons.tag,
      gradientColors: [0xFF11998E, 0xFF38EF7D],
      createDocument: () {
        final now = DateTime.now();
        return StoryDocument(
          id: 'sale_${now.millisecondsSinceEpoch}',
          createdAt: now,
          updatedAt: now,
          backgroundGradient: [0xFF0F2027, 0xFF203A43, 0xFF2C5364],
          filterId: 'clarendon',
          elements: [
            TextLayer(
              id: 'text_sale_1',
              text: '⚡ FLASH SALE ⚡',
              color: Colors.yellowAccent,
              fontFamily: 'BebasNeue',
              transform: TransformData(
                matrix: Matrix4.identity()..setTranslationRaw(0.0, -180.0, 0.0),
              ),
            ).toJson(),
            TextLayer(
              id: 'text_sale_2',
              text: 'UP TO 50% OFF TODAY ONLY',
              color: Colors.white,
              fontFamily: 'Inter',
              transform: TransformData(
                matrix: Matrix4.identity()..setTranslationRaw(0.0, -110.0, 0.0),
              ),
            ).toJson(),
            TimerLayer(
              id: 'timer_sale',
              duration: '12:00:00',
              transform: TransformData(
                matrix: Matrix4.identity()..setTranslationRaw(0.0, 20.0, 0.0),
              ),
            ).toJson(),
            StickerLayer(
              id: 'sticker_sale_1',
              url: '🔥',
              transform: TransformData(
                matrix: Matrix4.identity()..setTranslationRaw(0.0, 140.0, 0.0),
              ),
            ).toJson(),
          ],
        );
      },
    ));

    // 3. Minimalist Aesthetic Quote
    register(StoryTemplate(
      id: 'template_quote',
      name: 'Daily Inspiration',
      category: 'Minimal',
      icon: LucideIcons.quote,
      gradientColors: [0xFF654EA3, 0xFFEAAFC8],
      createDocument: () {
        final now = DateTime.now();
        return StoryDocument(
          id: 'quote_${now.millisecondsSinceEpoch}',
          createdAt: now,
          updatedAt: now,
          backgroundGradient: [0xFF654EA3, 0xFFEAAFC8],
          filterId: 'valencia',
          effectId: 'grain',
          elements: [
            TextLayer(
              id: 'text_quote_1',
              text: '“Do what makes your soul shine.”',
              color: Colors.white,
              fontFamily: 'AbrilFatface',
              transform: TransformData(
                matrix: Matrix4.identity()..setTranslationRaw(0.0, -60.0, 0.0),
              ),
            ).toJson(),
            TextLayer(
              id: 'text_quote_2',
              text: '— Today’s Reminder —',
              color: Colors.white70,
              fontFamily: 'Inter',
              transform: TransformData(
                matrix: Matrix4.identity()..setTranslationRaw(0.0, 40.0, 0.0),
              ),
            ).toJson(),
          ],
        );
      },
    ));

    // 4. New Post Announcement
    register(StoryTemplate(
      id: 'template_new_post',
      name: 'New Post Alert',
      category: 'Social',
      icon: LucideIcons.megaphone,
      gradientColors: [0xFF00F2FE, 0xFF4FACFE],
      createDocument: () {
        final now = DateTime.now();
        return StoryDocument(
          id: 'new_post_${now.millisecondsSinceEpoch}',
          createdAt: now,
          updatedAt: now,
          backgroundGradient: [0xFF00F2FE, 0xFF4FACFE],
          effectId: 'light_leaks',
          elements: [
            TextLayer(
              id: 'text_np_1',
              text: 'NEW POST ALERT 🚨',
              color: Colors.white,
              fontFamily: 'BebasNeue',
              transform: TransformData(
                matrix: Matrix4.identity()..setTranslationRaw(0.0, -150.0, 0.0),
              ),
            ).toJson(),
            StickerLayer(
              id: 'sticker_np_1',
              url: '📍',
              transform: TransformData(
                matrix: Matrix4.identity()..setTranslationRaw(0.0, 0.0, 0.0),
              ),
            ).toJson(),
            TextLayer(
              id: 'text_np_2',
              text: 'Tap to check out the full story!',
              color: Colors.white,
              fontFamily: 'Inter',
              transform: TransformData(
                matrix: Matrix4.identity()..setTranslationRaw(0.0, 100.0, 0.0),
              ),
            ).toJson(),
          ],
        );
      },
    ));
  }
}
